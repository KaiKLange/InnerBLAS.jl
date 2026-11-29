# M1 repeats for upper SYMV and lower HEMV

For padded lower ComplexF64 HEMV, the ten case ratios had medians of 1.774 for Accelerate/Fast and 1.735 for OpenBLAS/Fast. Each case used three paired passes. Calibration drift was 1.18%. This fills the lower padded ComplexF64 cell of the [four-type comparison](../README.md).

The upper Float64 SYMV repeats exceeded the 5% drift limit with dense inputs (15.23%) and padded inputs (16.19%). All 270 rows passed numerical and allocation checks, including the NaN guards and Hermitian diagonal cases. The numbers describe one caller and five orders between 31 and 513.

Use the native M1 image of Julia 1.13.0 at revision 7af5d677. Extract experiments.tar.gz at the repository root and run the commands in sessions.json, substituting the checkout root for REPO. Set VECLIB_MAXIMUM_THREADS=1 and point INNERBLAS_ACCELERATE_DIAGNOSTICS at a writable directory. Run `python3 verify.py` here to check the raw records, SDK thread controls, source identity, calibration and timing ratios.
