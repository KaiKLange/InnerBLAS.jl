#!/bin/sh
# Third chain of the review: the package images of both commits, each built
# in a temporary depot in front of the user's, then their load times and the
# small triangles of focus.jl with the image of eff4a3d. Usage, from the
# repository root:
#   JULIA=julia sh doc/measurements/pull_review_m1_20261008/run3.sh \
#       <eff4a3d package> <fbe67a8 package> <eff4a3d snapshot> <fbe67a8 snapshot> <scratch>
# where a package directory holds Project.toml, Manifest.toml and src of the
# commit, a snapshot holds its src, and <scratch> receives the depots. The
# user depot and, by the trailing ':' of JULIA_DEPOT_PATH, the bundled ones
# follow the temporary depot, so that only InnerBLAS compiles.
set -u
D=doc/measurements/pull_review_m1_20261008
J=${JULIA:-julia}
OLDPKG=$1
NEWPKG=$2
B=$3
A=$4
S=$5
stamp() { echo "== $1 $(date +%T) $(sysctl -n vm.swapusage)"; }
build() {
    stamp "build $2"
    /usr/bin/time -p env JULIA_DEPOT_PATH="$1:$HOME/.julia:" $J --startup-file=no --project="$2" \
        -e 'using InnerBLAS; println(pathof(InnerBLAS))'
    ls -l "$1"/compiled/v*/InnerBLAS/*.dylib
}
load() {
    env JULIA_DEPOT_PATH="$1:$HOME/.julia:" $J --startup-file=no --project="$2" \
        -e 't = time_ns(); using InnerBLAS; println("load_seconds,", ARGS[1], ",", (time_ns() - t) / 1e9)' "$3"
}
build "$S/depot_fbe67a8" "$NEWPKG"
build "$S/depot_eff4a3d" "$OLDPKG"
stamp load
for i in 1 2 3 4 5 6 7; do
    load "$S/depot_eff4a3d" "$OLDPKG" eff4a3d
    load "$S/depot_fbe67a8" "$NEWPKG" fbe67a8
done
stamp focus-before-image
env JULIA_DEPOT_PATH="$S/depot_eff4a3d:$HOME/.julia:" JULIA_LOAD_PATH="$OLDPKG:@:@stdlib" \
    $J --startup-file=no --project=bench -t 1 $D/focus.jl "$B" "$A" before_image
echo "EXIT=$?"
stamp done
