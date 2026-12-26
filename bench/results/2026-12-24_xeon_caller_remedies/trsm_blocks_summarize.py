#!/usr/bin/env python3
"""Tables of the files of `trsm_blocks_times.jl`.

    python3 trsm_blocks_summarize.py DATA candidates LABEL [REGEX]
    python3 trsm_blocks_summarize.py DATA compare BEFORE AFTER [REGEX]
    python3 trsm_blocks_summarize.py DATA fit LABELS [REGEX]
    python3 trsm_blocks_summarize.py DATA rules BEFORE_LABELS AFTER_LABELS
    python3 trsm_blocks_summarize.py DATA rows LABELS [REGEX]
    python3 trsm_blocks_summarize.py FILE images [REGEX]

DATA holds `trsm_blocks_<label>_<type>_p<process>.csv`. `candidates` prints,
for each case of the label and each caller count, the time of every variant
in every process and its ratio to the variant `favx` of the same process.
`compare` prints, for the variants `fast` and `favx`, the times of the two
labels, their ratio per process and by the least time over the processes,
the ratio of the least times to MKL, and whether the digests and the
workspace sizes are equal. `fit` prints, for the labels of a list
separated by commas and every candidate variant, the ratio to its base
variant per process with one and with 8 callers and whether the case meets
the bounds of the record. `rules` prints the tables of the record: the
cells that a rule of the first tree with the rules reaches (a right solve
with `op(A) = A` has no upper bound on its rows there), by rule and type,
and the other cells; the two lists pair their labels in order. REGEX selects lines
by "type kernel case". `rows` prints the lines of `fit` for a tree with
the rules: `Fast` with the profile and the profile with `kc = 128`, each
against the profile as an explicit algorithm (`favx-kc256`). `images` reads a file of `trsm_blocks_builds.jl` or
`trsm_blocks_thin.jl` and prints, for each cell, variant and caller count,
the least time over the processes of each label, its ratio to that of the
first label, the times of the processes, and the workspace bytes where the
file holds them; REGEX selects lines by "type case variant".
Times are in microseconds: the least over the rounds of the slowest caller.
"""
import collections
import csv
import glob
import os
import re
import sys


def load(data, label):
    cells = collections.OrderedDict()
    for path in sorted(glob.glob(os.path.join(data, f"trsm_blocks_{label}_*_p*.csv"))):
        process = re.search(r"_p(\d+)\.csv$", path).group(1)
        with open(path) as f:
            for row in csv.DictReader(f):
                key = (row["type"], row["kernel"], row["case"])
                cell = cells.setdefault(key, collections.OrderedDict())
                entry = cell.setdefault((row["variant"], int(row["callers"])), {})
                entry[process] = (float(row["slowest_min_us"]), row["workspace"], row["digest"])
    return cells


def selected(key, pattern):
    return pattern is None or re.search(pattern, " ".join(key))


def candidates(data, label, pattern):
    for key, cell in load(data, label).items():
        if not selected(key, pattern):
            continue
        print(" ".join(key))
        for (variant, callers), entry in cell.items():
            base = cell.get(("favx", callers), {})
            parts = []
            for process, (us, workspace, digest) in sorted(entry.items()):
                ratio = us / base[process][0] if process in base else float("nan")
                parts.append(f"p{process} {us:10.2f} ({ratio:5.3f})")
            same = {e[2] for e in entry.values()} == {e[2] for e in base.values()}
            print(f"  {variant:14s} {callers} | " + " | ".join(parts) +
                  f" | bits of favx: {'yes' if same else 'no'}")


def compare(data, before, after, pattern):
    old, new = load(data, before), load(data, after)
    print("type kernel case | variant callers | before per process | after per process | "
          "after/before per process | of the least times | least/MKL before -> after | "
          "digest workspace")
    for key, cell in new.items():
        if not selected(key, pattern) or key not in old:
            continue
        for (variant, callers), entry in cell.items():
            if variant == "mkl" or (variant, callers) not in old[key]:
                continue
            base = old[key][(variant, callers)]
            b = [base[p][0] for p in sorted(base)]
            a = [entry[p][0] for p in sorted(entry)]
            pairs = [entry[p][0] / base[p][0] for p in sorted(entry) if p in base]
            mkl_b = min(e[0] for e in old[key][("mkl", callers)].values())
            mkl_a = min(e[0] for e in cell[("mkl", callers)].values())
            digest = {e[2] for e in base.values()} == {e[2] for e in entry.values()}
            workspace = {e[1] for e in base.values()} == {e[1] for e in entry.values()}
            print(f"{' '.join(key):34s} | {variant:5s} {callers} | " +
                  " ".join(f"{x:10.2f}" for x in b) + " | " +
                  " ".join(f"{x:10.2f}" for x in a) + " | " +
                  " ".join(f"{x:5.3f}" for x in pairs) + f" | {min(a) / min(b):5.3f} | " +
                  f"{min(b) / mkl_b:5.2f} -> {min(a) / mkl_a:5.2f} | " +
                  f"{'equal' if digest else 'differs'} {'equal' if workspace else 'differs'}")


def load_all(data, labels):
    cells = collections.OrderedDict()
    for label in labels.split(","):
        for key, cell in load(data, label).items():
            for name, entry in cell.items():
                cells.setdefault(key, collections.OrderedDict()).setdefault(name, {}).update(entry)
    return cells


# The base variant of a candidate: the blocks with the default tiles stand
# against `Fast()`, every other candidate against `Fast` with the profile.
BASES = {"favx-kc128": "favx", "favx-kc64": "favx", "packed-kc64": "favx",
         "blocks": "fast", "blocks-avx512": "favx"}


def verdict(one, eight):
    """The bounds of the record for the ratios of the processes of a case."""
    if max(eight) > 0.98:
        return "no gain of 2% with 8 callers"
    if max(one) > (1.05 if max(eight) <= 0.90 else 1.02):
        return "slower with one caller"
    return "pass"


def fit(data, labels, pattern, bases=None):
    bases = BASES if bases is None else bases
    print("type kernel case | candidate/base | one caller per process | 8 callers per process | bounds")
    for key, cell in load_all(data, labels).items():
        if not selected(key, pattern):
            continue
        for name, base in bases.items():
            ratios = {}
            for callers in (1, 8):
                e, b = cell.get((name, callers), {}), cell.get((base, callers), {})
                ratios[callers] = [e[p][0] / b[p][0] for p in sorted(e) if p in b]
            if ratios[1] and ratios[8]:
                print(f"{' '.join(key):34s} | {name}/{base} | " +
                      " ".join(f"{x:5.3f}" for x in ratios[1]) + " | " +
                      " ".join(f"{x:5.3f}" for x in ratios[8]) + " | " +
                      verdict(ratios[1], ratios[8]))


def rule_of(key, variant):
    """The rule of the first tree with the rules that reaches a cell and the group of its row, or None."""
    element, kernel, case = key
    shape, flags = case.split()
    m, n = (int(x) for x in shape.split("x"))
    is_complex = element.startswith("Complex")
    profile = variant == "favx"
    if kernel == "trsm" and flags[0] == "R":
        if profile and m >= 448:
            if flags[2] == "N" and (448 if is_complex else 512) <= n <= 640:
                return "right diagonal blocks, op(A) = A", "orders 448 to 640" if is_complex else "orders 512 to 640"
            if flags[2] != "N" and is_complex and 448 <= n <= 896:
                return "right diagonal blocks, op(A) transposed", "orders 448 to 896"
        return None
    thin = profile and is_complex and n < 32 and 448 <= m <= 1536
    group = (f"{'8' if n == 8 else '12 to 31'} columns, orders " +
             ("448 to 512" if m <= 512 else "960 to 1536"))
    if kernel == "trsm":
        if thin and flags[2] == "N":
            return "left diagonal blocks", group
        if element == "Float32" and 449 <= m <= 896 and 32 <= n <= m and not (m >= 512 and n <= m // 4):
            return "Float32 blocks", "orders 449 to 511" if m < 512 else "orders 512 to 896"
        if element == "Float64" and flags[2] != "N" and 448 <= m <= 1024 and 24 <= n <= 31:
            return "Float64 blocks", "24 and 31 columns"
        return None
    if thin and (kernel == "potrs" or flags[0] == "N"):
        return f"{kernel}! diagonal blocks", group
    return None


def span(values):
    return f"{min(values):.2f} to {max(values):.2f}"


def rules(data, before, after):
    old, new = load_all(data, before), load_all(data, after)
    ruled, other = collections.OrderedDict(), collections.OrderedDict()
    for key, cell in new.items():
        for (variant, callers), entry in cell.items():
            base = old.get(key, {}).get((variant, callers))
            if variant not in ("fast", "favx") or base is None:
                continue
            a, b = min(e[0] for e in entry.values()), min(e[0] for e in base.values())
            pairs = [entry[p][0] / base[p][0] for p in sorted(entry) if p in base]
            mkl_b = min(e[0] for e in old[key][("mkl", callers)].values())
            mkl_a = min(e[0] for e in cell[("mkl", callers)].values())
            digest = {e[2] for e in base.values()} == {e[2] for e in entry.values()}
            workspace = {e[1] for e in base.values()} == {e[1] for e in entry.values()}
            record = (a / b, max(pairs), b / mkl_b, a / mkl_a, digest, workspace, " ".join(key))
            rule = rule_of(key, variant)
            if rule is None:
                other.setdefault((key[0], variant, callers), []).append(record)
            else:
                name = "Fast()" if variant == "fast" else "profile"
                ruled.setdefault((rule[0], key[0], rule[1], name), {}).setdefault(callers, []).append(record)
    print("| Rule | Type | Cells | Variant | Count | After / before, 8 callers | Largest of a process | "
          "After / before, one caller | Largest of a process | To MKL before, 8 callers | To MKL after |")
    print("|:--|:--|:--|:--|--:|:--|--:|:--|--:|:--|:--|")
    for (rule, element, group, name), cells in ruled.items():
        one, eight = cells[1], cells[8]
        print(f"| {rule} | {element} | {group} | {name} | {len(eight)} | {span([r[0] for r in eight])} | "
              f"{max(r[1] for r in eight):.2f} | {span([r[0] for r in one])} | "
              f"{max(r[1] for r in one):.2f} | {span([r[2] for r in eight])} | "
              f"{span([r[3] for r in eight])} |")
    print()
    print("| Type | Variant | Callers | Cells | Geometric mean | Largest | Above 1.03 | Digests | Workspaces |")
    print("|:--|:--|--:|--:|--:|--:|--:|:--|:--|")
    above = []
    for (element, variant, callers), cells in other.items():
        ratios = [r[0] for r in cells]
        mean = 1.0
        for x in ratios:
            mean *= x ** (1 / len(ratios))
        slow = [r for r in cells if r[0] > 1.03]
        above += [(r[6], variant, callers, r[0], r[1]) for r in slow]
        name = "Fast()" if variant == "fast" else "profile"
        print(f"| {element} | {name} | {callers} | {len(cells)} | {mean:.3f} | {max(ratios):.3f} | "
              f"{len(slow)} | {sum(not r[4] for r in cells)} differ | {sum(not r[5] for r in cells)} differ |")
    print()
    for case, variant, callers, ratio, worst in above:
        print(f"above 1.03: {case} | {variant} {callers} | {ratio:.3f} of the least times | "
              f"{worst:.3f} largest of a process")


def images(path, pattern):
    times = collections.OrderedDict()
    labels = []
    extra = {}
    digests = collections.defaultdict(set)
    with open(path) as f:
        for line in f:
            if line.startswith("#"):
                continue
            fields = line.strip().split(",")
            label, _, kind, case, variant, callers, slowest = fields[:7]
            if not selected((kind, case, variant), pattern):
                continue
            label in labels or labels.append(label)
            key = (kind, case, variant, int(callers))
            times.setdefault(key, collections.OrderedDict()).setdefault(label, []).append(
                float(slowest))
            digests[(kind, case)].add(fields[8])
            if len(fields) > 10:
                extra[(key, label)] = fields[9]
    print("labels:", " ".join(labels))
    print("cells whose digests differ:", sorted(k for k, v in digests.items() if len(v) > 1))
    print("type case variant callers | least per label | ratio to the first label | per process"
          " | workspace bytes")
    for key, cell in sorted(times.items(), key=lambda item: (item[0][3], item[0][:3])):
        least = [min(cell[label]) if label in cell else float("nan") for label in labels]
        ratios = " ".join(f"{x / least[0]:5.3f}" for x in least[1:])
        each = " ; ".join(" ".join(f"{x:.1f}" for x in cell.get(label, [])) for label in labels)
        sizes = " ".join(extra.get((key, label), "-") for label in labels)
        print(f"{key[0]} {key[1]:14s} {key[2]:9s} {key[3]}"
              f" | {' '.join(f'{x:9.1f}' for x in least)} | {ratios} | {each} | {sizes}")


def main(args):
    data, mode = args[0], args[1]
    if mode == "candidates":
        candidates(data, args[2], args[3] if len(args) > 3 else None)
    elif mode == "compare":
        compare(data, args[2], args[3], args[4] if len(args) > 4 else None)
    elif mode == "fit":
        fit(data, args[2], args[3] if len(args) > 3 else None)
    elif mode == "rules":
        rules(data, args[2], args[3])
    elif mode == "rows":
        fit(data, args[2], args[3] if len(args) > 3 else None,
            {"favx": "favx-kc256", "favx-kc128": "favx-kc256"})
    elif mode == "images":
        images(data, args[2] if len(args) > 2 else None)
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
