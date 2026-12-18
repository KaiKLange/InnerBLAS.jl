"""Evidence shared by the measurement queue and study exporter."""
import math


def checked_row(record, row, bounded=False):
    """Whether the row passed its numerical and allocation checks.

    With `bounded`, the row must also hold a finite error ratio of at most
    one, whatever the flag of its bound.
    """
    if row.get("check_passed") is not True or "error" in row:
        return False
    level1 = (record.get("backend_config") == "explicit study variants"
              and str(record.get("suite", "")).startswith("level1-"))
    if "allocated" in row:
        if row["allocated"] is not False:
            return False
    elif not level1 or "allocated_bytes" not in row:
        return False
    count = row.get("allocated_bytes", 0)
    if type(count) is not int or count != 0:
        return False
    # Exact comparisons do not have a normalized error.
    if str(record.get("suite", "")).startswith("level2-") and "error_ratio" not in row:
        return False
    ratio = row.get("error_ratio", 0)
    if type(ratio) not in (int, float):
        return False
    # bench/check.jl passes a row whose bound is inconclusive or diagnostic
    # unless the error is not finite: the ratio is then NaN or exceeds one.
    if not bounded and row.get("check_flag") in ("inconclusive", "diagnostic"):
        return not math.isinf(ratio) and not ratio < 0
    return math.isfinite(ratio) and 0 <= ratio <= 1
