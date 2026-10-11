#!/bin/sh
# The source modules require PrecompileTools as a direct dependency.
set -eu
TMP="$1"
JULIA=${JULIA:-julia}
OUT="$(pwd)/doc/measurements/pull_review_m1_20261010"
python3 - "$TMP" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
env = p / "paired-env"
env.mkdir(exist_ok=True)
project = (p / "after/bench/Project.toml").read_text()
project = project.replace('[deps]\n', '[deps]\nPrecompileTools = "aea7be01-6a6a-4083-8856-8a6e6704d82a"\n')
(env / "Project.toml").write_text(project.replace('".."', '"../after"'))
manifest = (p / "after/bench/Manifest.toml").read_text()
(env / "Manifest.toml").write_text(manifest.replace('".."', '"../after"'))
PY
export JULIA_DEPOT_PATH="$TMP/depot:$HOME/.julia"
export JULIA_IMAGE_THREADS=1 JULIA_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
"$JULIA" --startup-file=no --project="$TMP/paired-env" \
    "$OUT/paired.jl" "$TMP" "$OUT/paired.tsv"
