# X4.586SX

[简体中文](README.md) · [English](README.en.md)

An integer-only x86 soft CPU core stripped out of ZYNQ7020-i8086 (v2.6), derived from [ao486](https://github.com/alfikpl/ao486) and tuned for Xilinx 7-series FPGAs (XC7Z020 at 80 MHz). No hardware x87 FPU is included; attach a standalone `i86767` if floating-point hardware is needed.

## Scope and status (v1.0)

An `ao486`-style sequential microcode pipeline serializes memory and stack instructions across read, memory, execute and writeback handshakes, leaving base CPI around 4–5. This release collects the practical ceiling of upgrades that fit without rewriting the core from scratch:

- Pentium P5 integer and system instructions: `CPUID` (`EFLAGS.ID`), `RDTSC`, `RDMSR`/`WRMSR`, `CMPXCHG8B`, `CR4`, and 4 MiB PSE large pages (separate 4-entry 4 MiB TLB alongside a 4-way set-associative 4 KiB TLB)
- Decoupled `decode_buffer` feedback, removed debug registers, 64 KiB L1 instruction cache, closing timing at 80 MHz on XC7Z020-2
- Toggleable 256-entry BHT + 8-entry RAS branch predictor (`bpred_unit.v`, `ENABLE_BPRED`)
- 8-byte aligned fast path for `REP MOVSW`/`MOVSD` and `REP STOSW`/`STOSD` (`ENABLE_FAST_STR`)

Pushing integer IPC further into `z486` / `TetriumSX` territory (0.4–0.5 DMIPS/MHz) is not viable on an `ao486`-like microarchitecture and requires a new frontend/backend. This core is published as v1.0 in archival form.

## Measured numbers

- Area (XC7Z020, CPU core only): ~20.9k Slice LUTs, 4 DSP48E1
- Clock: 80 MHz (XC7Z020-2 slow corner, zero violations)
- Dhrystone 2.1 (`clang -march=i486 -O2 -fno-builtin`, all benchmark procedures `noinline`):
  - Byte-loop `strcpy/strcmp/memcpy`: ~3,697 cyc/Dhrystone (~12.3 DMIPS @ 80 MHz)
  - Standard `REP MOVSD` + 32-bit `strcpy/strcmp`: ~3,123 cyc/Dhrystone (~14.6–15.0 DMIPS, ~0.187 DMIPS/MHz)
- Aligned 2 KiB string bursts: 2.74x on `REP MOVSW`, 1.99x on `REP STOSW`, 1.40x on `REP MOVSD`
- Verification: 38 Verilator + Unicorn lockstep suites (117,319 commit/exception events, 13/13 fault injections detected)

## Simulation

Run the P5 ISA, 4 MiB paging and `#UD`/`#GP`/`#PF` self-test with Python 3 and Icarus Verilog (no FPGA or Vivado required):

    sudo apt install python3 iverilog
    python3 test.py

Expected output: `[PASS] X4.586SX P5 ISA + PSE + #UD/#GP/#PF self-test passed (POST=0xAA)`.

## Integration

Add all `.v` files under `rtl/ao486`, `rtl/ao486_common` and `rtl/x4586sx_top.v`, and add `rtl/ao486`, `rtl/ao486/autogen` and `rtl/ao486/commands` to the include search path.

- Instantiate `x4586sx` for an integer-only core (32-bit Avalon-MM memory bus + separate I/O bus, FPU ports tied off).
- Instantiate `ao486` directly if connecting an external x87 unit such as `i86767`.

## License

Derived from `ao486` (BSD-2-Clause notices retained in original source files). Released under [AGPL-3.0-only](LICENSE).
