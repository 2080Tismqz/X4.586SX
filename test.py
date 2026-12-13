"""Run the standalone X4.586SX integer core self-test using Icarus Verilog."""
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
WORK = ROOT / "work"
WORK.mkdir(exist_ok=True)

if not shutil.which("iverilog") or not shutil.which("vvp"):
    raise SystemExit("Install Icarus Verilog (iverilog and vvp) first.")

# Build P5 ISA + PSE + #UD/#GP/#PF integer test ROM (p5.hex) in work/
subprocess.run([sys.executable, str(ROOT / "sim" / "p5_sx_rom.py")], cwd=WORK, check=True)

rtl_files = []
for sub in ("rtl/ao486_common", "rtl/ao486", "rtl/ao486/memory", "rtl/ao486/pipeline"):
    rtl_files.extend(sorted((ROOT / sub).glob("*.v")))
# Exclude defines.v / startup_default.v from direct compile list (included via `include)
rtl_files = [f for f in rtl_files if f.name not in ("defines.v", "startup_default.v")]
rtl_files.append(ROOT / "rtl" / "x4586sx_top.v")
rtl_files.append(ROOT / "sim" / "tb_x4586sx.v")

out = WORK / "tb_x4586sx.vvp"
cmd = [
    "iverilog", "-g2005", "-DSIMULATION",
    "-I", str(ROOT / "rtl" / "ao486"),
    "-I", str(ROOT / "rtl" / "ao486" / "autogen"),
    "-I", str(ROOT / "rtl" / "ao486" / "commands"),
    "-o", str(out),
    *(str(f) for f in rtl_files),
]
subprocess.run(cmd, check=True)
res = subprocess.run(["vvp", str(out)], cwd=WORK, capture_output=True, text=True, check=True)
print(res.stdout.strip())
if "[PASS]" not in res.stdout or "[FAIL]" in res.stdout:
    raise SystemExit("Self-test failed.")
