# Build the documentation into doc/build:
#
#     julia --project=doc -e 'using Pkg; Pkg.instantiate()'
#     julia --project=doc doc/make.jl
#
# The build runs the examples of the user guide and fails on a public name
# without a docstring on a page, on a broken cross-reference and on an example
# that raises.
using Documenter
using InnerBLAS

# The repository is named, so that a clone with another origin builds the
# same source links.
makedocs(; sitename="InnerBLAS.jl", modules=[InnerBLAS], root=@__DIR__,
         repo=Remotes.GitHub("KaiKLange", "InnerBLAS.jl"),
         format=Documenter.HTML(; prettyurls=get(ENV, "CI", nothing) == "true",
                                edit_link="main"),
         checkdocs=:public,
         pages=["Home" => "index.md",
                "User guide" => "guide.md",
                "Fast policy" => "fast_policy.md",
                "Compilation and startup" => "compilation.md",
                "Reference" => ["reference/level1.md", "reference/level2.md",
                                "reference/level3.md", "reference/compositions.md",
                                "reference/derivatives.md", "reference/factorization_derivatives.md",
                                "reference/factorizations.md",
                                "reference/algorithms.md", "reference/profiles.md",
                                "reference/accuracy.md", "reference/internals.md"]])

# Deployment runs only in the documentation workflow on GitHub Actions.
get(ENV, "GITHUB_ACTIONS", nothing) == "true" &&
    deploydocs(; repo="github.com/KaiKLange/InnerBLAS.jl.git", devbranch="main",
               push_preview=false)
