# X4.586SX

[简体中文](README.md) · [English](README.en.md)

从 ZYNQ7020-i8086（v2.6）里剥离出来的纯整数 x86 软核，基于 [ao486](https://github.com/alfikpl/ao486) 改写，面向 Xilinx 7 系列 FPGA（XC7Z020，80 MHz）。不含硬件 x87 FPU（需要浮点可另接独立的 `i86767`）。

## 为什么停在 v1.0

`ao486` 这类顺序微码状态机结构，每条带访存或栈操作的指令都要串行走完读、访存、执行、写回握手，基础 CPI 天生在 4~5 拍左右。到这版为止，能不动底层架构加的东西基本都加完了：

- 补齐 Pentium P5 常用整数与系统指令：`CPUID`（`EFLAGS.ID`）、`RDTSC`、`RDMSR`/`WRMSR`、`CMPXCHG8B`、`CR4` 与 4 MB 大页（独立 4 项大页 TLB，4 KB TLB 改为 4 路组相联）
- 切断 `decode_buffer` 组合反馈环，去掉调试寄存器，配 64 KB L1 指令缓存，在 XC7Z020 上收敛到 80 MHz
- 可开关的轻量 BHT（256 项）+ RAS（8 项）分支预测（`bpred_unit.v`，`ENABLE_BPRED`）
- 8 字节对齐的 `REP MOVSW`/`MOVSD` 与 `REP STOSW`/`STOSD` 块搬运路径（`ENABLE_FAST_STR`）

再往上卷整数 IPC（例如去追 `z486` 或 `TetriumSX` 的 0.4~0.5 DMIPS/MHz），在 `ao486`-like 骨架上已经没有空间，必须推倒重写前端和访存后端。所以这个核按 v1.0 归档，不再继续加码。

## 实测数据参考

- 资源（XC7Z020，纯核不含 FPU 与 L2）：约 20.9k Slice LUT、4 个 DSP48E1
- 频率：80 MHz（XC7Z020-2 慢角零违例）
- Dhrystone 2.1（`clang -march=i486 -O2 -fno-builtin`，业务函数严格 `noinline`）：
  - 纯字节 `strcpy/strcmp/memcpy`：约 `3,697 cyc/Dhrystone`（~12.3 DMIPS @ 80 MHz）
  - 标准库级 `REP MOVSD` + 32 位 `strcpy/strcmp`：约 `3,123 cyc/Dhrystone`（~14.6–15.0 DMIPS，约 `0.187 DMIPS/MHz`）
- 串搬运（2 KB 对齐）：`REP MOVSW` 提速 2.74x，`REP STOSW` 提速 1.99x，`REP MOVSD` 提速 1.40x
- 验证：38 组 Verilator + Unicorn 锁步（117,319 条提交/异常事件，13 项注错全检出）

## 仿真

装好 Python 3 和 Icarus Verilog 就能跑自带的 P5 指令集、4 MB 大页与 `#UD`/`#GP`/`#PF` 自检，不需要 FPGA 或 Vivado：

    sudo apt install python3 iverilog
    python3 test.py

正常会输出 `[PASS] X4.586SX P5 ISA + PSE + #UD/#GP/#PF self-test passed (POST=0xAA)`。

## 接入

把 `rtl/ao486`、`rtl/ao486_common` 和 `rtl/x4586sx_top.v` 加入工程，把 `rtl/ao486`、`rtl/ao486/autogen`、`rtl/ao486/commands` 加入头文件搜索路径。

- 仅需整数核直接例化 `x4586sx`（32 位 Avalon-MM 访存总线 + 独立 I/O 总线，FPU 接口已拉低）。
- 需要外挂硬件 x87（例如 `i86767`）时，直接例化 `rtl/ao486/ao486.v`。
- 分支预测与 8 字节串搬运分别由 `bpred_unit.v` 的 `ENABLE_BPRED` 和 `read.v`/`write.v` 的 `ENABLE_FAST_STR` 控制，拉 0 即退回基础路径。

## 许可

基于原版 `ao486`（BSD-2-Clause，原文件头版权声明均完整保留）派生，本项目整体按 [AGPL-3.0-only](LICENSE) 发布。
