#!/usr/bin/env python3
"""Report committed blob bytes and a streamed gzip of git archive; no checkout edits."""
import argparse
import json
import subprocess
import zlib
from collections import defaultdict


def inventory(revision):
    commit = subprocess.check_output(
        ['git', 'rev-parse', '--verify', revision + '^{commit}'], text=True
    ).strip()
    entries = subprocess.check_output(['git', 'ls-tree', '-rlz', commit])
    groups = defaultdict(lambda: {'files': 0, 'blob_bytes': 0})
    largest = []
    for entry in entries.split(b'\0'):
        if not entry:
            continue
        meta, raw_path = entry.split(b'\t', 1)
        mode, kind, oid, size = meta.split()
        if kind != b'blob':
            raise ValueError('Inventory requires a tree without submodules')
        path = raw_path.decode('utf-8')
        count = int(size)
        group = 'measurements' if path.startswith('doc/measurements/') else 'other'
        groups[group]['files'] += 1
        groups[group]['blob_bytes'] += count
        largest.append({'path': path, 'blob_bytes': count})
    compressor = zlib.compressobj(level=6, wbits=31)
    compressed_bytes = 0
    with subprocess.Popen(['git', 'archive', '--format=tar', commit], stdout=subprocess.PIPE) as proc:
        while chunk := proc.stdout.read(1024 * 1024):
            compressed_bytes += len(compressor.compress(chunk))
        compressed_bytes += len(compressor.flush())
        if proc.wait():
            raise RuntimeError('git archive failed')
    return {
        'scope': 'committed_git_blobs_and_git_archive_gzip_v1',
        'commit': commit,
        'groups': dict(groups),
        'total_files': sum(g['files'] for g in groups.values()),
        'total_blob_bytes': sum(g['blob_bytes'] for g in groups.values()),
        'git_archive_gzip_level6_bytes': compressed_bytes,
        'zlib_version': zlib.ZLIB_VERSION,
        'largest_files': sorted(largest, key=lambda r: (-r['blob_bytes'], r['path']))[:20],
        'limits': 'Committed tree only; excludes working-tree edits and Git history. Blob totals include symlink target text, not filesystem allocation or installed size. Gzip bytes describe git archive with zlib level 6, not a registry server response or an export-filtered package. No files are extracted or modified.',
    }


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('revision', nargs='?', default='HEAD')
    args = parser.parse_args()
    print(json.dumps(inventory(args.revision), indent=2, sort_keys=True))
