# Source this once before starting the package image builds. Record each
# child immediately so that a failed build cannot be hidden by a later one.
builds=
wait_for_builds() {
    status=0
    for build in $builds; do
        if ! wait "${build%%:*}"; then
            echo "Image build failed. See $out/build_${build#*:}.log" >&2
            status=1
        fi
    done
    return "$status"
}
