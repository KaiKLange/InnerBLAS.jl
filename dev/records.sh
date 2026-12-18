#!/bin/sh
# The data files of the measurement records (bench/results) are on the branch
# `records`, under the paths that they have beside their reports and scripts
# on `main`. `main` ignores them: bench/results/.gitignore holds the patterns
# of the data files. This script moves them between that branch and the
# working tree without checking the branch out. The branch also holds the
# built theory, doc/theory/theory.pdf, so that an installation of the
# package downloads neither.
#
#   dev/records.sh fetch [path...]
#       Write the data files under the paths into the working tree. Without
#       a path, write those of every record.
#   dev/records.sh status [path...]
#       List the data files under the paths of the working tree that the
#       branch does not hold or holds with other contents.
#   dev/records.sh archive "message" path...
#       Add those files to the branch in one commit with the message.
#   dev/records.sh theory
#       Build doc/theory with latexmk, or with three runs of pdflatex where
#       latexmk is missing, and add the PDF to the branch in one commit
#       whose message names the source revision.
#
# The paths are directories or files under bench/results, taken literally:
# a path with a `..` component is rejected, and `*` or `?` match only
# themselves. The branch is the local `records`, or `origin/records` where
# there is no local one; `archive` then creates the local branch from it.
# `archive` and `theory` build their commit on the commit that the branch
# held when they started and fail, without a change, where the local branch
# has another value by the time they move it, as after another `archive`
# that ran meanwhile; run the command again then. Nothing is pushed.
set -eu

usage() {
    sed -n '2,30p' "$0" | sed 's/^# \{0,1\}//' >&2
    exit 2
}

cd "$(git rev-parse --show-toplevel)"
patterns=bench/results/.gitignore
[ -f "$patterns" ] || { echo "records: $patterns is missing" >&2; exit 1; }

source_ref() {
    if git rev-parse -q --verify refs/heads/records >/dev/null; then
        echo refs/heads/records
    elif git rev-parse -q --verify refs/remotes/origin/records >/dev/null; then
        echo refs/remotes/origin/records
    else
        echo "records: no branch records; run: git fetch origin records" >&2
        exit 1
    fi
}

check_paths() {
    for path in "$@"; do
        case "$path" in
            */.. | */../*)
                echo "records: $path has a parent directory component" >&2; exit 1 ;;
            bench/results | bench/results/*) ;;
            *) echo "records: $path is not under bench/results" >&2; exit 1 ;;
        esac
    done
}

# Move the local branch to the commit `$1`, built on the commit `$2` that the
# branch `$3` held at the start of the command. The update requires that the
# local branch still holds that commit, or still does not exist where the
# command read origin/records, so that a commit that another command added
# meanwhile stays on the branch.
move_branch() {
    if [ "$3" = refs/heads/records ]; then
        expected=$2
    else
        expected=""
    fi
    git update-ref -m "$4" refs/heads/records "$1" "$expected" 2>/dev/null || {
        echo "records: the branch records changed during the command; run it again" >&2
        exit 1
    }
    echo "records: $(git rev-parse --short "$1") on the branch records"
}

# Write to stdout the tree of the branch with the data files of the working
# tree under the paths added.
tree_with() (
    ref=$1
    shift
    tmp=$(mktemp -d) || exit 1
    index=$tmp/index
    trap 'rm -f "$index" "$tmp/files"; rmdir "$tmp"' EXIT
    GIT_INDEX_FILE=$index git read-tree "$ref" || exit 1
    git --literal-pathspecs ls-files -z --others --ignored \
        --exclude-from="$patterns" -- "$@" > "$tmp/files" || exit 1
    GIT_INDEX_FILE=$index git update-index --add -z --stdin < "$tmp/files" || exit 1
    GIT_INDEX_FILE=$index git write-tree
)

# Write the data files that the branch `$1` holds under the path `$2` into
# the working tree. The archive is complete before a file is written: the
# status of a pipeline is that of its last command, and `tar` accepts a
# stream that ends between two entries.
fetch_path() (
    tmp=$(mktemp) || exit 1
    trap 'rm -f "$tmp"' EXIT
    git --literal-pathspecs archive "$1" -- "$2" > "$tmp" || {
        echo "records: no complete archive of $2; nothing is written for it" >&2
        exit 1
    }
    tar -xf "$tmp"
)

[ $# -ge 1 ] || usage
command=$1
shift
case "$command" in
    fetch)
        [ $# -ge 1 ] || set -- bench/results
        check_paths "$@"
        ref=$(source_ref)
        for path in "$@"; do
            path=${path%/}
            if git cat-file -e "$ref:$path" 2>/dev/null; then
                fetch_path "$ref" "$path"
            else
                echo "records: the branch holds no data under $path" >&2
            fi
        done
        ;;
    status)
        [ $# -ge 1 ] || set -- bench/results
        check_paths "$@"
        ref=$(source_ref)
        tree=$(tree_with "$ref" "$@")
        git diff --name-status "$ref" "$tree"
        ;;
    archive)
        [ $# -ge 2 ] || usage
        message=$1
        shift
        check_paths "$@"
        ref=$(source_ref)
        base=$(git rev-parse --verify "$ref^{commit}")
        tree=$(tree_with "$base" "$@")
        if [ "$tree" = "$(git rev-parse "$base^{tree}")" ]; then
            echo "records: the branch holds every data file under the paths"
            exit 0
        fi
        git diff --name-status "$base" "$tree"
        commit=$(git commit-tree "$tree" -p "$base" -m "$message")
        move_branch "$commit" "$base" "$ref" "records: archive"
        ;;
    theory)
        [ $# -eq 0 ] || usage
        ref=$(source_ref)
        base=$(git rev-parse --verify "$ref^{commit}")
        revision=$(git rev-parse --short HEAD)
        [ -z "$(git status --porcelain -- doc/theory)" ] ||
            revision="$revision with uncommitted changes of doc/theory"
        (
            cd doc/theory
            if command -v latexmk >/dev/null; then
                latexmk -interaction=nonstopmode -halt-on-error >/dev/null || exit 1
            else
                mkdir -p build
                for run in 1 2 3; do
                    pdflatex -interaction=nonstopmode -halt-on-error \
                        -output-directory=build theory.tex >/dev/null || exit 1
                done
            fi
        ) || { echo "records: the build failed; see doc/theory/build/theory.log" >&2; exit 1; }
        index=$(mktemp)
        rm -f "$index"
        GIT_INDEX_FILE=$index git read-tree "$base"
        blob=$(git hash-object -w doc/theory/build/theory.pdf)
        GIT_INDEX_FILE=$index git update-index --add \
            --cacheinfo "100644,$blob,doc/theory/theory.pdf"
        tree=$(GIT_INDEX_FILE=$index git write-tree)
        rm -f "$index"
        commit=$(git commit-tree "$tree" -p "$base" \
            -m "Build the theory from main at $revision")
        move_branch "$commit" "$base" "$ref" "records: theory"
        ;;
    *) usage ;;
esac
