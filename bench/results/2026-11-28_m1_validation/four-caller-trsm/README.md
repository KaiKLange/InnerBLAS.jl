# Four ComplexF32 right solves on the M1

Four concurrent callers compared the default and explicit NEON triangular solve profiles on padded matrices. Each caller solved against a lower triangular factor as stored, with orders 255 and 513 and 7, 16 or 48 rows in the right-hand side. Both profiles passed all numerical and allocation checks on 36 rows. Calibration drift was 8.42%, above the 5% limit, so these measurements do not select a profile.

Run `julia --project=bench --compiled-modules=existing --threads=4 bench/trsm_callers.jl 4 padded ComplexF32 N --profile=neon` on native Julia 1.13.0 at revision 5277c6ae. Run `python3 verify.py` here to check the input grid, four callers, matrix strides, workspace, results and calibration.
