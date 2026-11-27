const REPO_ROOT = normpath(joinpath(@__DIR__, ".."))
const MEASUREMENT_DIR = joinpath(REPO_ROOT, "doc", "measurements")

# Directories of generated output, relative to the repository root, that the
# source fingerprint excludes.
const GENERATED_DIRS = ("doc/measurements",)

"""
    git_state(root = REPO_ROOT; exclude = GENERATED_DIRS) -> (commit, dirty, diff_hash)

Return the commit, whether the tree has uncommitted changes, and a SHA-256
fingerprint of those changes. The fingerprint includes the binary diff from
HEAD and the paths, file types and contents of untracked files. Ignored files
are excluded, and so are the directories in `exclude`, relative to `root`,
which hold generated output such as measurement records: writing a record
must not change the identity of the source that produced it. A clean tree
has an empty fingerprint.
"""
function git_state(root::AbstractString=REPO_ROOT; exclude=GENERATED_DIRS)
    git(args...) = read(`git -C $root $args`, String)
    # Pathspecs: the whole tree except the excluded directories.
    spec = ["."; [":(exclude)$d" for d in exclude]]
    commit = chomp(git("rev-parse", "HEAD"))
    dirty = !isempty(git("status", "--porcelain", "--untracked-files=all", "--", spec...))
    diff_hash = ""
    if dirty
        changes = IOBuffer()
        write(changes, git("diff", "--binary", "--no-ext-diff", "--no-textconv", "HEAD",
                           "--", spec...), '\0')
        paths = sort!(split(git("ls-files", "--others", "--exclude-standard", "-z", "--",
                                spec...), '\0'; keepempty=false))
        for path in paths
            fullpath = joinpath(root, path)
            kind, digest = if islink(fullpath)
                ("symlink", bytes2hex(sha256(readlink(fullpath))))
            else
                ("file", bytes2hex(open(sha256, fullpath)))
            end
            write(changes, path, '\0', kind, '\0', digest, '\0')
        end
        diff_hash = bytes2hex(sha256(take!(changes)))
    end
    return (; commit, dirty, diff_hash)
end
