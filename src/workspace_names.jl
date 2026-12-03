# Names of the workspace queries by kernel. Kernels of one family share a
# query, which is defined under the name of one kernel of the family; each
# other kernel of the family has a name of its own for it here. A name is a
# second binding of the same function: it adds no method and no compiled
# code, and an error message of the query carries the name of its
# definition.

"""
    hemv_workspace_size(T, n[, alg]) -> Int

The workspace query of `hemv!`: another name of [`symv_workspace_size`](@ref),
which states the size and the checks.
"""
const hemv_workspace_size = symv_workspace_size

"""
    trmv_workspace_size(T, n[, alg]) -> Int

The workspace query of `trmv!`: another name of [`trsv_workspace_size`](@ref),
which states the size and the checks.
"""
const trmv_workspace_size = trsv_workspace_size

"""
    her_workspace_size(T, n[, alg]) -> Int

The workspace query of `her!`: another name of [`syr_workspace_size`](@ref),
which states the size and the checks.
"""
const her_workspace_size = syr_workspace_size

"""
    syr2_workspace_size(T, n[, alg]) -> Int

The workspace query of `syr2!`: another name of [`syr_workspace_size`](@ref),
which states the size and the checks.
"""
const syr2_workspace_size = syr_workspace_size

"""
    her2_workspace_size(T, n[, alg]) -> Int

The workspace query of `her2!`: another name of [`syr_workspace_size`](@ref),
which states the size and the checks.
"""
const her2_workspace_size = syr_workspace_size

"""
    hemm_workspace_size(T, side, m, n[, alg]) -> Int
    hemm_workspace_size(T[, alg]) -> Int

The workspace query of `hemm!`: another name of [`symm_workspace_size`](@ref),
which states the size and the checks.
"""
const hemm_workspace_size = symm_workspace_size

"""
    herk_workspace_size(T, n, k[, alg]) -> Int
    herk_workspace_size(T[, alg]) -> Int

The workspace query of `herk!`: another name of [`syrk_workspace_size`](@ref),
which states the size and the checks.
"""
const herk_workspace_size = syrk_workspace_size

"""
    syr2k_workspace_size(T, n, k[, alg]) -> Int
    syr2k_workspace_size(T[, alg]) -> Int

The workspace query of `syr2k!`: another name of [`gemmt_workspace_size`](@ref),
which states the size and the checks.
"""
const syr2k_workspace_size = gemmt_workspace_size

"""
    her2k_workspace_size(T, n, k[, alg]) -> Int
    her2k_workspace_size(T[, alg]) -> Int

The workspace query of `her2k!`: another name of [`gemmt_workspace_size`](@ref),
which states the size and the checks.
"""
const her2k_workspace_size = gemmt_workspace_size

"""
    sygst_workspace_size(T, itype, n[, alg]) -> Int

The workspace query of `sygst!`: another name of [`hegst_workspace_size`](@ref),
which states the size and the checks.
"""
const sygst_workspace_size = hegst_workspace_size

"""
    hecong_workspace_size(T, trans, m, n[, alg]) -> Int

The workspace query of `hecong!`: another name of [`sycong_workspace_size`](@ref),
which states the size and the checks.
"""
const hecong_workspace_size = sycong_workspace_size

"""
    congruence_workspace_size(T, trans, m, n[, alg]) -> Int

The workspace query of `congruence!`: another name of [`sycong_workspace_size`](@ref),
which states the size and the checks.
"""
const congruence_workspace_size = sycong_workspace_size

"""
    he2cong_workspace_size(T, trans, m, n[, alg]) -> Int

The workspace query of `he2cong!`: another name of [`sy2cong_workspace_size`](@ref),
which states the size and the checks.
"""
const he2cong_workspace_size = sy2cong_workspace_size

"""
    herkw_workspace_size(T, n, k[, alg]) -> Int

The workspace query of `herkw!`: another name of [`syrkw_workspace_size`](@ref),
which states the size and the checks.
"""
const herkw_workspace_size = syrkw_workspace_size

"""
    hemm_pullback_workspace_size(T, side, m, n[, alg]) -> Int

The workspace query of `hemm_pullback_a!` and `hemm_pullback_b!`: another name of [`symm_pullback_workspace_size`](@ref),
which states the size and the checks.
"""
const hemm_pullback_workspace_size = symm_pullback_workspace_size

"""
    herk_pullback_workspace_size(T, n, k[, alg]) -> Int

The workspace query of `herk_pullback!`: another name of [`syrk_pullback_workspace_size`](@ref),
which states the size and the checks.
"""
const herk_pullback_workspace_size = syrk_pullback_workspace_size
