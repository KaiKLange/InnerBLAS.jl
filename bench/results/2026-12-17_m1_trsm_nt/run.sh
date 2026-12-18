#!/bin/bash
# Run from the repository root. Keep the original and experimental depots separate.
set -eu
here="$(cd "$(dirname "$0")" && pwd)"
out="$(cd "$1" && pwd)"
j="$2"
base="$out/base"
study="$PWD/bench/results/2026-12-17_m1_compilation"
trial="$out/candidate"
pkg="$trial/InnerBLAS.jl"
export JULIA_CPU_TARGET=native JULIA_IMAGE_THREADS=1 JULIA_NUM_PRECOMPILE_TASKS=1
export OPENBLAS_NUM_THREADS=1 VECLIB_MAXIMUM_THREADS=1

check_power() {
    date
    pmset -g batt | grep 'AC Power'
    pmset -g live | grep -E 'lowpowermode[[:space:]]+0$'
}
build() {
    /usr/bin/time -p caffeinate -is "$j" --startup-file=no -t1 --project="$1" -e \
        'Base.compilecache(Base.identify_package("InnerBLAS")); using InnerBLAS;
         @show pathof(InnerBLAS) InnerBLAS.PRECOMPILE_TYPES'
    caffeinate -is "$j" --startup-file=no -t1 --project="$1" --compiled-modules=strict \
        "$study/census.jl" > "$out/raw/$2.toml"
}

check_power
test "$(git rev-parse HEAD:src)" = 19b18e2d1bab149fcc2b77fc38ed4f92134acf80
git diff --quiet HEAD -- src ext Project.toml bench/Project.toml bench/Manifest.toml
export JULIA_DEPOT_PATH="$base/depot:$HOME/.julia:"
mkdir "$base" "$out/raw" "$trial"
mkdir -p "$base/depot" "$pkg/bench" "$trial/depot"
python3 "$study/run.py" "$base" "$j" build census --images all none
cp "$base/raw/all.toml" "$out/raw/"
cp -R src ext Project.toml "$pkg/"
cp bench/Project.toml bench/Manifest.toml "$pkg/bench/"
patch -d "$pkg" -p1 -i "$here/nt.patch"
export JULIA_DEPOT_PATH="$trial/depot:$HOME/.julia:"
build "$pkg/bench" nt

# Empty workloads expose the first-call compilation of the diagonal helpers.
cp "$base/raw/none.toml" "$out/raw/"
mkdir "$trial/none"
for file in Project.toml Manifest.toml; do
    sed "s|path = \"\.\.\"|path = \"$pkg\"|" "bench/$file" > "$trial/none/$file"
done
cp "$base/none/LocalPreferences.toml" "$trial/none/"
build "$trial/none" nt-none
measure() {
    for process in 1 2 3; do
        check_power
        if caffeinate -is "$j" --startup-file=no -t1 --project="$project" --compiled-modules=strict \
            "$here/measure.jl" "$mode" "${pair%-*}" "${pair#*-}" "$out/raw"; then
            check_power
            return
        fi
        check_power
        # Only retry a grid that exhausted all five calibration attempts.
        test "$mode" = grid && test "$process" -lt 3 || exit 1
        python3 - "$out/raw/grid-$pair" <<'PY'
from pathlib import Path
import sys
import tomllib

for i in range(1, 6):
    if not tomllib.loads(Path(f"{sys.argv[1]}-{i}.toml").read_text())["drift"] > 0.05:
        sys.exit("A completed grid passed calibration. Inspect the process failure.")
PY
        mkdir "$out/rejected-$pair-$process"
        mv "$out/raw/grid-$pair-"*.toml "$out/rejected-$pair-$process/"
    done
}

batch() {
    mode="$1"
    shift
    for pair in "$@"; do
        if [ "${pair%-*}" = base ]; then
            root="$base"
            project=bench
        else
            root="$trial"
            project="$pkg/bench"
        fi
        if [ "$mode" = cold ]; then project="$root/none"; fi
        export JULIA_DEPOT_PATH="$root/depot:$HOME/.julia:"
        echo "$mode $pair"
        measure
    done
}

batch grid base-18731 nt-18731 nt-20118 base-20118
batch cold base-18731 nt-18731 nt-20118 base-20118
batch cold base-31415 nt-31415 nt-27182 base-27182
batch grid base-31415 nt-31415 nt-27182 base-27182
python3 "$here/compare.py" "$out"
