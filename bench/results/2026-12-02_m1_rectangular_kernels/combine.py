"""Merge qualified whole-grid and small-batch comparisons, checking case coverage."""
import argparse
import csv
from collections import defaultdict
from contextlib import redirect_stdout
from pathlib import Path
from statistics import median
import tempfile

from report import GROUPS,write_summary
from subsets import assess


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("root",type=Path)
    parser.add_argument("output",type=Path)
    parser.add_argument("--partial",action="store_true")
    args=parser.parse_args()
    args.output.mkdir(exist_ok=True,parents=True)
    with tempfile.TemporaryDirectory() as work:
        raw=Path(work)/"rows.csv"
        with (args.output/"sessions.csv").open("w") as stream, redirect_stdout(stream):
            write_summary(args.root,raw,True)
        with raw.open() as stream:
            data=csv.DictReader(stream)
            fields=[*data.fieldnames,"protocol"]
            rows=[dict(row,protocol="full-grid") for row in data]
    seen={(r["family"],int(r["seed"]),int(r["index"]),r["arm"]) for r in rows}
    assert len(seen)==len(rows)
    with (args.output/"subset-sessions.csv").open("w") as stream:
        log=csv.writer(stream,lineterminator="\n")
        log.writerow(("session","accepted","median_drift","individual_pairs_within_5pct","min_control","max_control"))
        for path in sorted((args.root/"subsets").glob("*.toml.gz")):
            d,stats=assess(args.root,path)
            log.writerow((path.name,*stats))
            if not stats[0]:
                continue
            family,seed = d["family"],d["seed"]
            labels=GROUPS[family][2]
            by_arm={(r["index"],r["arm"]):r for r in d["rows"]}
            for i in d["indices"]:
                for arm in labels[1:]:
                    key=family,seed,i,arm
                    assert key not in seen
                    seen.add(key)
                    base="scalar" if family=="lu" and arm=="vector" else labels[0]
                    a,b=by_arm[i,base],by_arm[i,arm]
                    rat=sorted(y/x for x,y in zip(a["times"],b["times"],strict=True))
                    flags="".join(a.get(k,"") for k in ("side","uplo","trans","transA","transB","diag"))
                    vals=(family,seed,i,a["eltype"],a["m"],a["n"],a.get("k",""),flags,a["beta"],a["layout"],
                          base,arm,a.get("route",""),b.get("route",""),1e9*median(a["times"]),1e9*median(b["times"]),
                          median(rat),rat[1],rat[-2],"small-batch")
                    rows.append(dict(zip(fields,vals,strict=True)))
    with (args.output/"pairs.csv").open("w") as stream:
        out=csv.DictWriter(stream,fieldnames=fields,lineterminator="\n")
        out.writeheader()
        out.writerows(rows)
    expected={(fam,seed,i,arm) for fam,(count,_,arms) in GROUPS.items()
              for seed in (40177,51329) for i in range(1,count+1) for arm in arms[1:]}
    missing=expected-seen
    c=defaultdict(set)
    for fam,seed,i,_ in missing:
        c[fam,seed].add(i)
    for key,indices in sorted(c.items()):
        print(*key,"unqualified case indices",sorted(indices))
    assert seen<=expected
    if not args.partial:
        assert not missing
    print(f"{len(seen)} of {len(expected)} case/seed comparisons qualified.")


if __name__=="__main__":
    main()
