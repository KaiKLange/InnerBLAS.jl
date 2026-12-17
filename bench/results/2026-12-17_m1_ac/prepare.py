"""Build the AC probes from the checked fixtures at the measured revision."""
from pathlib import Path
from shutil import copyfile
import subprocess
import sys

here = Path(__file__).resolve().parent
out = Path(sys.argv[1]).resolve()
out.mkdir(exist_ok=True)
base = Path("bench/results/2026-12-16_m1_native")
old = Path("bench/results/2026-12-16_m1_workspace_symv")
copyfile(base / "symv.jl", out / "symv.jl")
copyfile(here / "pull.jl", out / "pull.jl")
runner = (old / "run.py").read_text().split('if __name__')[0]
(out / "session.py").write_text(runner)
# Keep the native image checks and bracket each grid with full calibration.
s = (base / "study.jl").read_text()
cal = (old / "study.jl").read_text()
s = s[:s.index("    GC.gc()")] + cal[cal.index("    buffers = H.calibration_buffers"):cal.index("    @assert source == H.git_state()")] + s[s.index("    @assert source == H.git_state()"):]
s = s.replace("IB.with_task_workspace(f, fast, T, dims, side, 'L', a, A, B, b, C)",
              "f(side, 'L', a, A, B, b, C, fast)")
s = s.replace("    @assert bytes > 0", """    selected = IB.takes_task_workspace(f,fast,dims,A,B,C)
    @assert (bytes > 0) == selected""")
s = s.replace("(1, 2)\n            shapes", "(1, 2, 3)\n            shapes")
s = s.replace("5k÷4,2k)", "5k÷4,2k,3k)")
s = s.replace("2i,2j),1:2:2i,1:2:2j", "2i,step*j),1:2:2i,1:step:step*j")
(out / "study.jl").write_text(s)

# Replay the preceding threshold policy using the same checked driver.
s = (base / "triangle.jl").read_text()
# Rebuild the historical control even when checking the data at a later revision.
src = subprocess.check_output(["git", "show", "04096a3d06ad60a65e5161a51892569fac28e290:src/fast_level2.jl"], text=True)
driver = src[src.index("function triangular_checked!"):src.index("# Orders at which copying")]
driver = driver.replace("function triangular_checked!", "function previous_checked!")
driver = driver.replace("fast_copy_order(f, T, n)", "(f === trsv! ? n >= 95 : (T === Float64 && n >= 193) || (T === Float32 && n >= 511))")
s = s.replace("# Preserve the entry", """@eval IB begin
""" + driver + """end
function previous(f::F, u, op, A, x, ws) where F
    IB.previous_checked!(f, IB.uplo_flag(u) isa IB.Upper, IB.op_flag(op, eltype(A)),
                         IB.diag_flag('N'), A, x, ws, IB.Fast())
end

# Preserve the entry""")
s = s.replace("arms = (() -> f(u,op,'N',A,x,IB.Fast()), supplied,", "arms = (() -> previous(f,u,op,A,x,ws), supplied,")
(out / "triangle.jl").write_text(s)
