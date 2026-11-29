# M1 NEON packing with noncontiguous HERK outputs

For one caller writing a transposed output view, transposed-input ComplexF32 HERK took 0.740 times the shipped time across the five shapes that change driver at order 96. The candidate/shipped ratios ranged from 0.568 to 0.863. The output had strides (n, 1). Calibration drift was 3.29%.

All four sessions passed 168 numerical and allocation checks. The two-caller transposed-output run and both runs with output row stride two exceeded 5% calibration drift. Two [shorter stride-two repeats](repeats/sessions.json) passed another 60 checks on fresh inputs. Their drift was 11.31% for one caller and 8.84% for two callers. The throughput of the stride-two output remains unresolved.

The public calls used a workspace sized for each policy. The [unit-stride comparison](../rank-k-shared/README.md) gives timing and memory costs for five triangular products. All records here include actual output strides and the byte count per caller. Orders below 96 and from 128 served as controls.

Extract each experiments archive at the root of the revision in its sessions.json. Run the recorded commands with native Julia 1.13.0 on the M1, substituting the repository path for REPO. Run `python3 verify.py` here and `python3 repeats/verify.py` to check the inputs, output layouts, workspace sizes, hashes, calibration and paired timings.
