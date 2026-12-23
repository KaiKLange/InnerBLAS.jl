import copy
import csv
import gzip
import io
import json
import math
import pathlib
import shutil
import subprocess
import sys
import tempfile
import tomllib
import unittest

from study_statistics import ratio_interval


def toml_value(value):
    if isinstance(value, bool):
        return str(value).lower()
    if isinstance(value, dict):
        return '{' + ', '.join(json.dumps(k) + '=' + toml_value(v)
                               for k, v in value.items()) + '}'
    if isinstance(value, list):
        return '[' + ', '.join(map(toml_value, value)) + ']'
    if isinstance(value, float) and not math.isfinite(value):
        return 'nan' if math.isnan(value) else 'inf'
    return json.dumps(value)


def record(suite, baseline='default', candidate='current', count=3, paired=False):
    calibration = dict(
        fma={'Float64': dict(peak_gflops=1.0, peak_gflops_per_caller={'1': 1.0})},
        level_bandwidth={'1': {'L2': {'read': 2.0}, 'memory': {'read': 3.0}}},
        levels=[{'name': 'L2'}], load_before={}, load_after={}, power_mode={},
        machine_settings={}, core_class={},
    )
    rows = []
    for i in range(1, count + 1):
        for variant, factor in ((baseline, 1.0), (candidate, 0.5 + i / (10 * count))):
            row = dict(kernel='gemm!', m=7, n=5, k=256, variant=variant,
                       eltype='Float64', seconds_min=1e-6 * factor,
                       seconds_median=2e-6 * factor, check_passed=True,
                       allocated=False, error_ratio=0.1)
            row['block' if paired else 'pass'] = i
            if paired:
                row.update(pair='shape', order='AB' if i % 2 else 'BA')
            rows.append(row)
    result = dict(
        suite=suite, run_id=suite, innerblas_commit='fixturecommit', complete=True,
        innerblas_dirty=False, source_changed=False, t_min=1e-9,
        calibration_before=calibration, calibration_after=copy.deepcopy(calibration),
        calibration_drift=0.0, disturbed=False, rows=rows,
    )
    result['blocks' if paired else 'passes'] = count
    return result


class ExportStudies(unittest.TestCase):
    def test_missing_calibration_readings_in_either_snapshot(self):
        from export_studies import drift, validate
        root = pathlib.Path(__file__).resolve().parents[1]
        with (root / 'test/fixtures/calibration_drift.toml').open('rb') as file:
            fixture = tomllib.load(file)
        data = record('level2-test')
        before, after = 'calibration_before', 'calibration_after'
        data[before] = data[after] = fixture['calibration']
        self.assertEqual(drift(data), 0.0)
        for path in fixture['missing']:
            for phase in (before, after):
                with self.subTest(path=path, phase=phase):
                    partial = copy.deepcopy(data[phase])
                    node = partial
                    for key in path[:-1]:
                        node = node[key]
                    del node[path[-1]]
                    bad = {**data, phase: partial}
                    self.assertEqual(drift(bad), math.inf)
                    with self.assertRaises(ValueError):
                        validate(bad, 'fixture')

    def test_explicit_baseline(self):
        from export_studies import pair_record
        data = record("level2-test", "named-reference", "default")
        for row in data["rows"]:
            row["baseline"] = "named-reference"
        pairs = pair_record(data, "fixture")
        self.assertEqual([p["variant"] for p in pairs], ["default", "default"])
        data["rows"][0]["baseline"] = "default"
        with self.assertRaises(ValueError):
            pair_record(data, "fixture")

    def test_unmeasured_last_cache_level_is_not_compared(self):
        from export_studies import drift, validate
        data = record('level2-test')
        for phase in ('calibration_before', 'calibration_after'):
            data[phase]['level_bandwidth']['8'] = {'L2': {'read': math.nan},
                                                   'memory': {'read': 3.0}}
        self.assertEqual(drift(data), 0.0)
        self.assertEqual(drift(data, skip_unmeasured=False), math.inf)
        validate(data, 'fixture')
        # A record written before the rule stores infinite drift.
        data.update(calibration_drift=math.inf, disturbed=True)
        validate(data, 'fixture')
        data['calibration_drift'] = 0.5
        with self.assertRaises(ValueError):
            validate(data, 'fixture')
        # Unmeasured in one calibration only, or unmeasured memory, is infinite drift.
        data['calibration_after']['level_bandwidth']['8']['L2']['read'] = 2.0
        self.assertEqual(drift(data), math.inf)
        for phase in ('calibration_before', 'calibration_after'):
            data[phase]['level_bandwidth']['8'] = {'L2': {'read': math.nan},
                                                   'memory': {'read': math.nan}}
        self.assertEqual(drift(data), math.inf)

    def test_level2_pairs_and_evidence(self):
        from export_studies import validate, pair_record
        for base in ("default-workspace", "default-no-workspace", "gemv-batch"):
            data = record("level2-test", base)
            validate(data, "fixture")
            pairs = pair_record(data, "fixture")
            self.assertEqual([r["baseline"] for r in pairs], [base, base])
            for field in ("check_passed", "allocated", "error_ratio"):
                bad = copy.deepcopy(data)
                del bad["rows"][0][field]
                with self.assertRaises(ValueError):
                    validate(bad, "fixture")
            # A study row needs an error within its bound, whatever the flag of the bound.
            bad = copy.deepcopy(data)
            bad["rows"][0].update(check_flag="inconclusive", error_ratio=float("nan"))
            with self.assertRaises(ValueError):
                validate(bad, "fixture")

    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = pathlib.Path(self.temp.name)
        self.bench = self.root / 'bench'
        self.measurements = self.root / 'doc/measurements'
        self.bench.mkdir()
        self.measurements.mkdir(parents=True)
        source = pathlib.Path(__file__).resolve().parent
        for name in ('export_studies.py', 'study_statistics.py', 'record_checks.py'):
            shutil.copyfile(source / name, self.bench / name)

    def write_record(self, filename, data):
        lines = [json.dumps(k) + ' = ' + toml_value(v)
                 for k, v in data.items() if k != 'rows']
        for row in data['rows']:
            lines += ['[[rows]]']
            lines += [json.dumps(k) + ' = ' + toml_value(v) for k, v in row.items()]
        (self.measurements / filename).write_text('\n'.join(lines) + '\n')

    def run_export(self, succeeds=True):
        output = self.root / 'output'
        run = subprocess.run(
            [sys.executable, str(self.bench / 'export_studies.py'), 'fixture', str(output), 'test'],
            capture_output=True, text=True,
        )
        if not succeeds:
            self.assertNotEqual(run.returncode, 0)
            return run
        self.assertEqual(run.returncode, 0, run.stderr)
        runs = json.loads((output / 'test_runs.json').read_text())
        def csv_rows(name):
            path = output / name
            return list(csv.DictReader(io.StringIO(gzip.decompress(path.read_bytes()).decode())))
        return runs, csv_rows('test_studies.csv.gz'), csv_rows('test_ratios.csv.gz')

    def test_reused_prefix_replaces_tables_when_pairs_or_runs_disappear(self):
        name = 'gemm-cache-sweep_fixture.toml'
        data = record('gemm-cache-sweep', 'baseline-default', 'candidate')
        self.write_record(name, data)
        runs, rows, ratios = self.run_export()
        self.assertEqual((len(runs), len(rows), len(ratios)), (1, 6, 2))

        data['rows'] = [row for row in data['rows'] if row['variant'] == 'candidate']
        self.write_record(name, data)
        runs, rows, ratios = self.run_export()
        self.assertEqual(runs[0]['row_count'], 3)
        self.assertEqual([row['variant'] for row in rows], ['candidate'] * 3)
        self.assertEqual(ratios, [])

        data['innerblas_commit'] = 'another-commit'
        self.write_record(name, data)
        self.assertEqual(self.run_export(), ([], [], []))
        for table, column in [('studies', 'seconds_min'), ('ratios', 'metric')]:
            with gzip.open(self.root / 'output' / f'test_{table}.csv.gz', 'rt') as stream:
                self.assertIn(column, csv.DictReader(stream).fieldnames)

    def test_nonfinite_calibration_is_retained_as_rejected(self):
        data = record('audit-routes-Float64', 'portable-fast', 'explicit-fast', 4, True)
        for phase in ('calibration_before', 'calibration_after'):
            data[phase]['calibration_version'] = 2
            data[phase]['fma']['Float64']['peak_gflops'] = math.nan
        data.update(calibration_drift=math.inf, disturbed=True)
        self.write_record('audit-routes-fixture.toml', data)
        runs, rows, ratios = self.run_export()
        self.assertEqual(len(rows), 8)
        self.assertTrue(runs[0]['disturbed'])
        self.assertIsNone(runs[0]['calibration_drift'])
        self.assertIsNone(runs[0]['calibration_before']['fma']['Float64']['peak_gflops'])
        self.assertTrue(all(row['disturbed'] == 'True' for row in ratios))

    def test_new_suites_use_their_baselines_and_header_counts(self):
        self.write_record('fast-selections_fixture.toml',
                          record('fast-selections', 'portable-fast', 'explicit-fast', 4, True))
        self.write_record('symv-focus-rows-Float64_fixture.toml', record('symv-focus-rows-Float64'))
        self.write_record('gemm-cache-sweep_fixture.toml',
                          record('gemm-cache-sweep', 'baseline-neon', 'mc96-kc128', 5))
        runs, rows, ratios = self.run_export()
        self.assertEqual(len(runs), 3)
        self.assertEqual(len(rows), 2 * (4 + 3 + 5))
        self.assertEqual(len(ratios), 6)
        by_suite = {row['suite']: row for row in ratios if row['metric'] == 'seconds_median'}
        selected = by_suite['fast-selections']
        self.assertEqual(selected['baseline'], 'portable-fast')
        self.assertEqual(selected['variant'], 'explicit-fast')
        self.assertEqual(selected['pairs'], '4')
        self.assertEqual(selected['interval_unavailable'], 'True')
        self.assertEqual(selected.get('ci95_low', ''), '')
        self.assertEqual(by_suite['gemm-cache-sweep']['baseline'], 'baseline-neon')
        self.assertEqual(by_suite['gemm-cache-sweep']['pairs'], '5')
        self.assertEqual(by_suite['symv-focus-rows-Float64']['baseline'], 'default')
        self.assertEqual(by_suite['symv-focus-rows-Float64']['variant'], 'current')
        self.assertNotEqual(by_suite['symv-focus-rows-Float64']['ci95_low'], '')
        factors = [0.5 + i / 40 for i in range(1, 5)]
        geometric = lambda values: math.exp(sum(map(math.log, values)) / len(values))
        self.assertAlmostEqual(float(selected['ratio']), geometric(factors))
        self.assertAlmostEqual(float(selected['ratio_AB']), geometric(factors[::2]))
        self.assertAlmostEqual(float(selected['ratio_BA']), geometric(factors[1::2]))
        self.assertAlmostEqual(float(selected['ratio_first_half']), geometric(factors[:2]))
        self.assertAlmostEqual(float(selected['ratio_second_half']), geometric(factors[2:]))

    def test_existing_exports_and_thirty_block_intervals_stay_supported(self):
        names = ('fast-changes-', 'fast-confirm-', 'level1-', 'level2-')
        for prefix in names:
            self.write_record(prefix + 'fixture.toml', record(prefix + 'fixture'))
        self.write_record('paired-fast_fixture.toml', record('paired-fast', 'unpeeled', 'fast', 30, True))
        selected = record('fast-selections', 'portable-fast', 'explicit-fast', 30, True)
        self.write_record('fast-selections-fixture.toml', selected)
        self.write_record('ignored_fixture.toml', record('ignored'))
        runs, rows, ratios = self.run_export()
        self.assertEqual(len(runs), 6)
        self.assertEqual(len(rows), 4 * 6 + 2 * 60)
        self.assertEqual(len(ratios), 12)
        pair = next(row for row in ratios if row['suite'] == 'paired-fast')
        self.assertEqual(pair['baseline'], 'unpeeled')
        self.assertEqual(pair['evidence'], 'within-session-paired')
        result = next(row for row in ratios if row['suite'] == 'fast-selections' and
                      row['metric'] == 'seconds_min')
        a = [row['seconds_min'] for row in selected['rows'] if row['variant'] == 'portable-fast']
        b = [row['seconds_min'] for row in selected['rows'] if row['variant'] == 'explicit-fast']
        expected = ratio_interval(a, b)
        for key in ('ratio', 'ci95_low', 'ci95_high', 'ratio_median', 'log_sd'):
            self.assertEqual(float(result[key]), expected[key])

    def test_single_pass_and_timer_floor_keep_raw_rows(self):
        data = record('gemm-cache-sweep', 'baseline-default', 'candidate', 1)
        self.write_record('gemm-cache-sweep-fixture.toml', data)
        runs, rows, ratios = self.run_export()
        self.assertEqual(len(rows), 2)
        self.assertTrue(all(row['pairs'] == '1' and row['interval_unavailable'] == 'True'
                            and row['direction'] == 'unresolved-replication' for row in ratios))
        data['rows'][0]['seconds_min'] = 0
        self.write_record('gemm-cache-sweep-fixture.toml', data)
        runs, rows, ratios = self.run_export()
        result = next(row for row in ratios if row['metric'] == 'seconds_min')
        self.assertEqual(result['direction'], 'unresolved-timer')
        self.assertEqual(result.get('ratio', ''), '')
        self.assertEqual(len(rows), 2)

    def test_incomplete_or_unbalanced_pairs_fail(self):
        data = record('fast-selections', 'portable-fast', 'explicit-fast', 4, True)
        data['rows'].pop()
        self.write_record('fast-selections_fixture.toml', data)
        self.run_export(succeeds=False)
        data = record('fast-selections', 'portable-fast', 'explicit-fast', 4, True)
        for row in data['rows']:
            row['order'] = 'AB'
        self.write_record('fast-selections_fixture.toml', data)
        self.run_export(succeeds=False)

    def test_memory_only_calibration_preserves_gate_and_summary(self):
        data = record('gemm-cache-sweep', 'baseline-default', 'candidate')
        for phase in ('calibration_before', 'calibration_after'):
            data[phase]['levels'] = []
            del data[phase]['level_bandwidth']['1']['L2']
        data['calibration_after']['level_bandwidth']['1']['memory']['read'] = 2.7
        data['calibration_drift'] = (3.0 - 2.7) / 3.0
        data['disturbed'] = True
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        runs, rows, ratios = self.run_export()
        self.assertEqual(len(runs), 1)
        self.assertEqual(len(rows), 6)
        self.assertEqual(len(ratios), 2)
        self.assertAlmostEqual(runs[0]['calibration_drift'], 0.1)
        self.assertTrue(all(row['disturbed'] == 'True' for row in ratios))
        for phase in ('calibration_before', 'calibration_after'):
            self.assertEqual(runs[0][phase]['levels'], [])
            self.assertEqual(runs[0][phase]['level_bandwidth'], data[phase]['level_bandwidth'])
        # The exporter still rejects a record whose reported drift omits
        # the changed memory rate when no cache levels were calibrated.
        data['calibration_drift'] = 0.0
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        self.run_export(succeeds=False)

    def test_incomplete_calibration_is_flagged_and_spectra_survive(self):
        data = record('gemm-cache-sweep', 'baseline-default', 'candidate')
        spectrum = {'1': {'read': [[4096, 100.0], [268435456, 10.0]]}}
        for phase in ('calibration_before', 'calibration_after'):
            data[phase]['levels'] = []
            del data[phase]['level_bandwidth']['1']['L2']
            data[phase]['bandwidth'] = spectrum
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        runs, rows, ratios = self.run_export()
        self.assertFalse(runs[0]['recorded_disturbed'])
        self.assertTrue(runs[0]['disturbed'])
        self.assertFalse(runs[0]['calibration_complete'])
        self.assertEqual(runs[0]['calibration_before']['bandwidth'], spectrum)
        self.assertTrue(all(row['disturbed'] == 'True' for row in ratios))
        for phase in ('calibration_before', 'calibration_after'):
            data[phase]['calibration_version'] = 2
            data[phase]['level_bandwidth']['1']['memory']['read'] = math.nan
        data['calibration_drift'] = math.inf
        data['disturbed'] = True
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        runs, _, _ = self.run_export()
        self.assertIsNone(runs[0]['calibration_drift'])
        self.assertIsNone(runs[0]['calibration_before']['level_bandwidth']['1']['memory']['read'])

    def test_synchronized_rounds_expose_a_slow_worker(self):
        data = record('gemm-cache-sweep', 'baseline-default', 'candidate')
        for row in data['rows']:
            row['policy'] = 'rounds'
            factor = 1.0 if row['variant'] == 'baseline-default' else 2.0
            row['seconds_slowest_min'] = 4e-6 * factor
            row['seconds_slowest_median'] = 5e-6 * factor
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        _, _, ratios = self.run_export()
        by_metric = {row['metric']: row for row in ratios}
        self.assertEqual(len(ratios), 4)
        self.assertLess(float(by_metric['seconds_min']['ratio']), 1)
        self.assertEqual(float(by_metric['seconds_slowest_min']['ratio']), 2)
        self.assertEqual(by_metric['seconds_slowest_min']['headline'], 'True')
        self.assertEqual(by_metric['seconds_min']['headline'], 'False')
        self.assertEqual(by_metric['seconds_slowest_median']['metric_scope'], 'synchronized-round')
        del data['rows'][0]['seconds_slowest_min']
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        self.run_export(succeeds=False)

    def test_dirty_source_is_rejected_and_incomplete_records_are_skipped(self):
        data = record('gemm-cache-sweep', 'baseline-default', 'candidate')
        data['innerblas_dirty'] = True
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        self.run_export(succeeds=False)
        data['complete'] = False
        self.write_record('gemm-cache-sweep_fixture.toml', data)
        self.assertEqual(self.run_export(), ([], [], []))


if __name__ == '__main__':
    unittest.main()
