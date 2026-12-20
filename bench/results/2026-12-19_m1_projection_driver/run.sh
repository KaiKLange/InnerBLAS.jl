#!/bin/sh
# Compare two source trees with the same dense GEMM precompile workload.
# Run from the repository root with the root project instantiated.
set -eu
out=$1
name=$2
revision=$3
d="$out/$name"
mkdir "$d"
git archive "$revision" src ext Project.toml > "$d/source.tar"
tar -xf "$d/source.tar" -C "$d"
cp Manifest.toml "$d/"
sed -i.bak '/^@setup_workload/,$d' "$d/src/precompile.jl"
cat >> "$d/src/precompile.jl" <<'JL'
@setup_workload begin
    @compile_workload begin
        for T in (Float32,Float64,ComplexF32,ComplexF64)
            for k in (1,32)
                A=ones(T,4096,k); B=ones(T,16,k); C=zeros(T,4096,16)
                ws=zeros(UInt8,gemm_workspace_size(T,4096,16,k,Fast()))
                gemm!('N','C',-one(T),A,B,one(T),C,ws,Fast())
            end
        end
    end
end
JL
export JULIA_DEPOT_PATH="$d/depot:$HOME/.julia:"
mkdir -p "$d/depot"
/usr/bin/time -l julia +1.13 -t1 --startup-file=no --project="$d" -e 'using InnerBLAS; @show pathof(InnerBLAS);'
find "$d/depot/compiled" -name '*.dylib' -path '*/InnerBLAS/*' -exec stat -f '%z %N' {} \;
julia +1.13 --startup-file=no --compiled-modules=existing --project="$d" -t2,0 \
    bench/results/2026-12-19_m1_projection/study.jl projection,focus,related 1981 \
    > "$out/$name.csv" 2> "$out/$name.log"
