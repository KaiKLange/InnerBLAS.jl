# Short real IAMAX on independent M1 inputs

The maximum form took less time than select in all seven Float32 stride-two
cases on seed 1103. The median maximum/select time ratio was 0.958, close to
0.964 on the original inputs. At unit stride the median was 0.972, but only
four of seven lengths favored maximum. The ratio ranged from 0.840 to 1.559.
The independent data support the stride-two result. They leave the unit-stride
choice dependent on length and input. [Original results](../README.md)

Five sessions covered Float32 and Float64 at strides one and two. Both
forms returned the reference index and allocated zero bytes in every case.
Only the Float32 session at seed 1103 met the 5% calibration limit
(3.35% drift). The other Float32 run reached 5.05%. The three Float64
runs reached 5.34%, 16.95% and 8.86%.

Each ratio is the geometric mean of three pass-matched ratios of median
batch times per call. The original report used minima within each pass.
The raw records retain both statistics. Use the cases and exact Julia
arguments in `sessions.json`, unpack `experiments.tar.gz` at the recorded
revision, and set one BLAS thread and one image thread. Run `python3
verify.py` here to verify the archived records and all 14 ratios.
