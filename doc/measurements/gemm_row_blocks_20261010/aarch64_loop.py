# Compile the IR of `aarch64_ir.jl` for an Apple M1 with the LLVM of
# llvmlite (`pip install llvmlite`), and count the instructions of the loop
# with the most fmla: all, fmla, loads, stores and those of the stack.
#
# Usage: python aarch64_loop.py <dir>/*.ll
import collections, re, sys
import llvmlite.binding as llvm

llvm.initialize_all_targets()
llvm.initialize_all_asmprinters()
triple = "arm64-apple-macosx"
tm = llvm.Target.from_triple(triple).create_target_machine(cpu="apple-m1", opt=3)
print("file\tinstructions\tfmla\tloads\tstores\tstack")
for path in sys.argv[1:]:
    src = open(path).read()
    src = re.sub(r'^target (triple|datalayout) = .*$', '', src, flags=re.M)
    src = re.sub(r'"(target-cpu|target-features|tune-cpu)"="[^"]*"', '', src)
    mod = llvm.parse_assembly(src)
    mod.triple = triple
    mod.data_layout = str(tm.target_data)
    lines = tm.emit_assembly(mod).splitlines()
    labels = {l[:-1]: i for i, l in enumerate(lines) if re.match(r'^LBB\w+:$', l)}
    best = None
    for i, l in enumerate(lines):
        m = re.match(r'^\s+b(\.\w+)?\s+(LBB\w+)', l)
        if m and m.group(2) in labels and labels[m.group(2)] < i:
            body = [b for b in lines[labels[m.group(2)] + 1:i + 1] if b.startswith('\t')]
            n = sum(b.split()[0].startswith('fmla') for b in body)
            if best is None or n > best[0]:
                best = (n, body)
    n, body = best
    ops = [b.split()[0] for b in body]
    loads = sum(o.startswith(('ld', 'ldr', 'ldp', 'ldur')) for o in ops)
    stores = sum(o.startswith(('st', 'str', 'stp', 'stur')) for o in ops)
    stack = sum(bool(re.search(r'\[(sp|x29)', b)) for b in body)
    print(f"{path.split('/')[-1]}\t{len(ops)}\t{n}\t{loads}\t{stores}\t{stack}")
