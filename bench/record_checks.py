"""Evidence shared by the measurement queue and study exporter."""
import math


def checked_row(record, row):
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
    return type(ratio) in (int, float) and math.isfinite(ratio) and 0 <= ratio <= 1
