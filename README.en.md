# X4.586SX

[简体中文](README.md) · [English](README.en.md)

An integer-only x86 soft CPU core modified from upstream [ao486](https://github.com/alfikpl/ao486), tuned for Xilinx 7-series FPGAs (XC7Z020 at 80 MHz). No hardware x87 FPU is included; attach a standalone [i86767](https://github.com/2080Tismqz/i86767) if floating-point hardware is needed.

## Architecture and upstream diff

Built on `ao486`'s 5-stage sequential microcode pipeline (`fetch → decode → microcode → read → execute → write`), collecting practical P5 ISA and Xilinx 7-series upgrades without rewriting the underlying microarchitecture:

| Area | Upstream `ao486` | Modified `X4.586SX` |
|---|---|---|
| ISA | 486SX base | Added Pentium P5 integer/system instructions: `CPUID` (`EFLAGS.ID`), `RDTSC`, `RDMSR`/`WRMSR`, `CMPXCHG8B`, `CR4`, 4 MiB PSE large pages |
| TLB & cache | 32-entry fully associative TLB, 16 KiB L1I | 4-way 4 KiB TLB + separate 4-entry 4 MiB TLB, 64 KiB L1I |
| Frontend & branch prediction | No branch prediction, `decode_buffer` combinational feedback | Decoupled feedback, stripped debug regs, toggleable 256-entry BHT + 8-entry RAS (`bpred_unit.v`, `ENABLE_BPRED`) |
| String ops | Element-by-element `REP MOVS/STOS` | Aligned 8-byte fast path for `REP MOVSW/MOVSD` and `REP STOSW/STOSD` (`ENABLE_FAST_STR`) |
| Primitives | Altera primitives | Generic synthesizable Verilog (`rtl/common`) for Xilinx 7-series |

## Why development stops at v1.0

An `ao486`-style sequential microcode pipeline serializes memory and stack instructions across read, memory, execute and writeback handshakes, keeping base CPI on real C code around 4–5. Reaching `z486` (~0.50 DMIPS/MHz) or `TetriumDX` (0.836 DMIPS/MHz) requires replacing the frontend and memory backend from scratch. This core is archived as v1.0.

## FPGA implementation and benchmark comparison

| Metric | `X4.586SX` (`XC7Z020-2`) | Upstream `ao486` (90 MHz) | `z486` latest (85 MHz) | `TetriumDX` (85 MHz) |
|---|---|---|---|---|
| Core area | ~20.9k Slice LUTs + 4 DSP48E1 | ~20k equiv. LUTs | ~16.3k ALMs (no FPU) | ~27.8k LUTs (incl. 48 KiB L1 + FPU) |
| Clock | 80 MHz (slow corner, 0 viol.) | 90 MHz | 85 MHz | 83.8–86.9 MHz (Artix-7 -1) |
| Dhrystone 2.1 (comparable) | **~0.187 DMIPS/MHz** (~15.0 DMIPS) | 0.194 DMIPS/MHz | ~0.50 DMIPS/MHz | 0.836 DMIPS/MHz (CPI 1.17) |

Measured highlights (`clang -march=i486 -O2 -fno-builtin`, all Dhrystone procedures `noinline`):
- **Tight ALU loop**: 1,200 instructions reduced from 2,160 to **1,920 cycles** (IPC `0.556 → 0.625`, +12.5%).
- **Dhrystone 2.1**: byte-loop `strcpy/strcmp/memcpy` at `3,697 cyc/Dhrystone` (~12.3 DMIPS @ 80 MHz, +13.1% over predictor-off); standard `REP MOVSD` + 32-bit `strcpy/strcmp` at `3,123 cyc/Dhrystone` (~15.0 DMIPS steady-state / `0.187 DMIPS/MHz`).
- **Aligned 2 KiB string bursts**: **2.74×** on `REP MOVSW`, **1.99×** on `REP STOSW`, **1.40×** on `REP MOVSD`.

## Simulation and verification

- Verified across 38 Verilator + Unicorn lockstep suites (117,319 commit/exception events, 4,395 stores, 17 fault entries, 13/13 fault injections detected).
- Standalone `test.py` tests `CPUID`, `EFLAGS.ID`, `RDTSC`, `RDMSR`/`WRMSR`, `CMPXCHG8B`, `CR4.PSE` 4 MiB paging, and `#UD`/`#GP`/`#PF` restart with no FPGA or Vivado required:

    sudo apt install python3 iverilog
    python3 test.py

Expected output: `[PASS] X4.586SX P5 ISA + PSE + #UD/#GP/#PF self-test passed (POST=0xAA)`.

## Integration

Add all `.v` files under `rtl/core`, `rtl/common` and `rtl/x4586sx_top.v`, and add `rtl/core`, `rtl/core/autogen` and `rtl/core/commands` to the include search path.

- **Integer-only**: instantiate `x4586sx` (32-bit Avalon-MM burst memory bus, separate I/O bus, interrupt and A20; FPU ports tied off).
- **With external FPU**: instantiate `rtl/core/ao486.v` and connect `fpu_*` directly to `i86767_fpu`.
- **Feature toggles**: `ENABLE_BPRED` in `bpred_unit.v` and `ENABLE_FAST_STR` in `read.v`/`write.v` revert cleanly to baseline behavior when set to 0.

## License

Modified from `ao486` (BSD-2-Clause notices retained in original source files). Released under [AGPL-3.0-only](LICENSE).
