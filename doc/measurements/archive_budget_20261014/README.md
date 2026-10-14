# Committed evidence size

`inventory.json` measures commit `61417376fb516e89e7b7d010906034f31f92bcac`:

| Scope | Files | Blob bytes |
| --- | ---: | ---: |
| Measurement evidence | 1,392 | 154,704,920 |
| Other tracked content | 209 | 2,312,725 |
| Total | 1,601 | 157,017,645 |

A level-6 gzip stream of `git archive` is 24,696,838 bytes. Measurements account
for 98.5% of tracked blob bytes. This is a committed-tree inventory, not disk
usage, Git history size, a registry download, or an installed-package measurement.
The record lists its zlib version and the twenty largest files. Symlink bytes
are the target text, not the size of the linked file.

Reproduce from the repository root with Python 3.8 or later and Git:

```sh
python3 dev/archive_budget.py 61417376fb516e89e7b7d010906034f31f92bcac
```

The script streams the archive without extracting it, records no hostname or
absolute checkout path, and does not modify the checkout. Its blob totals and
file count were independently checked against `git cat-file --batch-check`;
the gzip count was checked against a separate `gzip -n -6` stream. Compression
implementations can produce different byte counts; the blob totals do not
depend on compression.

The [retention policy](../RETENTION.md) defines what a release archive must
preserve. Bulk evidence remains tracked; this inventory does not implement a
migration or claim to reduce distribution size.
