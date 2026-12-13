# X4.586SX

[简体中文](README.md) · [English](README.en.md)

基于原版 [ao486](https://github.com/alfikpl/ao486) 改写的纯整数 x86 软核，面向 Xilinx 7 系列 FPGA（XC7Z020，80 MHz）。不含硬件 x87 FPU（需要浮点可另接独立的 [i86767](https://github.com/2080Tismqz/i86767)）。

## 架构与改版对照

保留 `ao486` 的 5 级顺序微码执行骨架（`fetch → decode → microcode → read → execute → write`），在此基础上完成了针对 Xilinx 7 系列与 Pentium P5 兼容性的收口改动：

| 模块 | 原版 `ao486` | 本改版 `X4.586SX` |
|---|---|---|
| 指令集 | 486SX 基础指令集 | 补齐 Pentium P5 常用整数/系统指令：`CPUID`（`EFLAGS.ID`）、`RDTSC`、`RDMSR`/`WRMSR`、`CMPXCHG8B`、`CR4`、4 MB 大页（PSE） |
| TLB 与缓存 | 32 项全相联 TLB、16 KB L1I | 4 路组相联 4 KB TLB + 独立 4 项全相联 4 MB 大页 TLB、64 KB L1I |
| 前端与分支预测 | 无分支预测、`decode_buffer` 组合反馈环 | 切断反馈环、去调试寄存器、新增可开关 256 项 BHT + 8 项 RAS（`bpred_unit.v`，`ENABLE_BPRED`） |
| 串搬运 | 逐元素 `REP MOVS/STOS` | 新增 8 字节对齐 `REP MOVSW/MOVSD` 与 `REP STOSW/STOSD` 块路径（`ENABLE_FAST_STR`） |
| 存储/乘法原语 | Altera 原语 | 替换为通用可综合 Verilog（`rtl/common`），适配 Xilinx 7 系列 |

## 为什么停在 v1.0

`ao486` 这类顺序微码状态机结构，每条带访存或栈操作的指令都要串行走完读、访存、执行、写回握手，真实 C 代码下的基础 CPI 天生在 4~5 拍左右。到这版为止，不动底层架构能加的优化基本已经到头；若要进一步追 `z486`（`~0.50 DMIPS/MHz`）或 `TetriumDX`（`0.836 DMIPS/MHz`），必须推倒重写前端与访存后端。因此本核以 v1.0 归档，不再继续加码。

## FPGA 实现与性能对比

| 指标 | `X4.586SX`（`XC7Z020-2`） | 原版 `ao486`（90 MHz） | `z486` 最新版（85 MHz） | `TetriumDX`（85 MHz） |
|---|---|---|---|---|
| 核面积 | ~20.9k Slice LUT + 4 DSP48E1 | ~20k 等效 LUT | ~16.3k ALM（无 FPU） | ~27.8k LUT（含 48 KB L1 + FPU） |
| 频率 | 80 MHz（慢角零违例） | 90 MHz | 85 MHz | 83.8–86.9 MHz（Artix-7 -1） |
| Dhrystone 2.1（同口径） | **~0.187 DMIPS/MHz**（~15.0 DMIPS） | 0.194 DMIPS/MHz | ~0.50 DMIPS/MHz | 0.836 DMIPS/MHz（CPI 1.17） |

本核各项细测（`clang -march=i486 -O2 -fno-builtin`，Dhrystone 业务函数严格 `noinline`）：
- **热循环 IPC**：1,200 条指令循环由 2,160 拍降至 **1,920 拍**（IPC `0.556 → 0.625`，+12.5%）。
- **Dhrystone 2.1**：纯字节库循环 `3,697 cyc/Dhrystone`（~12.3 DMIPS @ 80 MHz，较关闭预测提速 +13.1%）；换用标准 `REP MOVSD` + 32 位 `strcpy/strcmp` 后 `3,123 cyc/Dhrystone`（稳态 ~15.0 DMIPS / `0.187 DMIPS/MHz`）。
- **2 KB 对齐串搬运**：`REP MOVSW` 提速 **2.74×**，`REP STOSW` 提速 **1.99×**，`REP MOVSD` 提速 **1.40×**。

## 仿真与验证

- 38 组 Verilator + Unicorn 锁步回归通过（117,319 条提交/异常事件、4,395 次逻辑写入、17 次异常入口、13 项注错全部检出）。
- 随包提供独立自检 `test.py`，覆盖 `CPUID`、`EFLAGS.ID`、`RDTSC`、`RDMSR`/`WRMSR`、`CMPXCHG8B`、`CR4.PSE` 4 MB 大页与 `#UD`/`#GP`/`#PF` 异常重启，无需 FPGA 或 Vivado：

    sudo apt install python3 iverilog
    python3 test.py

正常输出 `[PASS] X4.586SX P5 ISA + PSE + #UD/#GP/#PF self-test passed (POST=0xAA)`。

## 接口与接入

将 `rtl/core`、`rtl/common` 和 `rtl/x4586sx_top.v` 加入工程，并将 `rtl/core`、`rtl/core/autogen`、`rtl/core/commands` 加入头文件搜索路径。

- **纯整数核**：例化 `x4586sx`（32 位 Avalon-MM 突发访存总线 + 独立 I/O 总线 + 中断与 A20，FPU 接口已拉低）。
- **外挂 FPU**：直接例化 `rtl/core/ao486.v`，可将 `fpu_*` 接口直连到 `i86767_fpu`。
- **特性开关**：分支预测由 `bpred_unit.v` 的 `ENABLE_BPRED` 控制，8 字节串搬运由 `read.v`/`write.v` 的 `ENABLE_FAST_STR` 控制，置 0 即退回基础路径。

## 许可

基于原版 `ao486`（BSD-2-Clause，原文件头版权声明均完整保留）改写，本项目整体按 [AGPL-3.0-only](LICENSE) 发布。
