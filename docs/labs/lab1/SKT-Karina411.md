# Lab 1 · Jiujiuyi Gao (@SKT-Karina411)

Guide: [../lab1_sim.md](../lab1_sim.md).

## Regression

- Date and commit (`git log -1 --oneline`): 2026-11-26, `3951e6d docs(labs): add Lab 1 (simulation, regression and bug hunt) (#7)`
- Result (number of PASS lines in `summary.rpt`): 33 / 33 PASS

| Case | Cycles | Instr | IPC | Flush | Stall ID |
|------|--------|-------|-----|-------|----------|
| perf_alu_chain | 777 | 649 | 0.835 | 63 | 0 |
| perf_branch_loop | 648 | 392 | 0.605 | 127 | 0 |
| perf_loadstore_loop | 330 | 234 | 0.709 | 31 | 0 |
| perf_mul_loop | 122 | 74 | 0.607 | 15 | 16 |

## Pipeline

**Q1. Load-use** (screenshot in the PR description)

- Cycles `add` waits in ID: 1. `if_id_pc` stays at `0x10` for two cycles (105–125 ns).
- Hazard-unit outputs high while it waits: `stall_pc_h`, `stall_if_id`, `bubble_id_ex`. `flush` is 0.
- `forward_a` / `forward_b` when `add` is in EX, and why: both are 1 (MEM/WB). When `add` is in EX, `lw` is already in MEM/WB and EX/MEM holds the bubble. The load data is only ready after MEM, so it cannot come from EX/MEM.

**Q2. Forwarding without a stall**

- PC of an instruction with an operand from EX/MEM: `0x0C` (`add x1, x1, x3`, `forward_b = 2`, `x3` comes from `addi x3` at `0x08`).
- PC of an instruction with an operand from MEM/WB: `0x10` (`add x1, x1, x3`, `forward_b = 1`, `x3` from `0x08`; `forward_a = 2` at the same time).

**Q3. Taken branch**

- Cycles per iteration, and how you got it: about 5. 648 cycles / 128 iterations ≈ 5.06. The loop has 3 instructions, so each taken `bne` costs 2 extra cycles. In the waveform `flush` goes high every 50 ns (165 ns, 215 ns).
- What happens to the two instructions after `bne`: `0x14` and `0x18` are fetched, then thrown away. IF/ID becomes a NOP and EX gets two bubbles. `flush` is high for only 1 cycle per branch, so `flush = 127` but the real cost is 2 × 127 cycles.

**Q4. Multiply and divide**

- `MUL` cycles: 2. In `perf_mul_loop` there are 16 `mul` and `stall_id = 16`, so 1 extra cycle each.
- `DIV` cycles (about): about 34. In the waveform of `muldiv`, `div` at `0x2c` stays in EX from 215 ns to 555 ns, and the front end stalls for 33 cycles. Divide by zero is faster, so the average in `muldiv` is lower.
- Signal that holds the front end: `stall_pc_h` and `stall_if_id`. `bubble_id_ex` stays 0.

**Q5. Bus wait state and flush** (idea is enough)

When `bus_stall` is high the whole pipeline is frozen, and the branch is still in ID/EX. If it flushes now, it clears the branch itself, not the wrong instructions after it. So the flush has to wait until the stall ends and the branch leaves EX.

**Q6. IPC and one idea to raise it**

IPC: `perf_alu_chain` 0.835, `perf_branch_loop` 0.605, `perf_loadstore_loop` 0.709, `perf_mul_loop` 0.607. The lowest is `perf_branch_loop`. Branches are resolved in EX, so every taken branch costs 2 cycles. Idea: resolve branches in ID (only 1 cycle lost), or add simple branch prediction (for example predict backward branches as taken).

## Bug hunt

### Bug 1

- Failing cases: 32 of 33 (all except `replay_ibus_store`). The simulation aborts very early.
- First wrong instruction (case, PC, what differs): `smoke`, PC `0x0C` (`bne x2, x3`). `forward_b` is 0 instead of 2, so it reads the old `x3` and jumps to `fail`. In `fail`, `sw s5` also gets `forward_b = 0`, so tohost gets `0x00` instead of `0x02`.
- Root cause (file, signal): `rtl/torv_forwarding_unit.sv`, `forward_b`. The EX/MEM condition compares `ex_mem_rd` with `id_ex_rs1` instead of `id_ex_rs2`.
- Fix: `ex_mem_rd == id_ex_rs1` → `ex_mem_rd == id_ex_rs2`

### Bug 2

- Failing cases: `hazard`, `bus_mix_dbus_sbus`
- First wrong instruction (case, PC, what differs): `hazard`, PC `0x74` (`sw s2, 12(gp)`). It comes right after `lw s2` at `0x70`, but there is no stall and `forward_b = 0`, so it stores the old `s2`. Then `lw s3` at `0x78` reads 0 instead of 42 and `bne` at `0x7C` goes to `fail`.
- Root cause (file, signal): `rtl/torv_hazard_unit.sv`, `uses_rs2`. `OP_STORE` is missing, so the load-use check ignores the store data register.
- Fix: `OP_REG, OP_BR: uses_rs2 = 1'b1;` → `OP_REG, OP_STORE, OP_BR: uses_rs2 = 1'b1;`

### Bug 3

- Failing cases: `branch`, `compare_edges`, `flush`, `hazard`, `hazard_branch_mem_stall`
- First wrong instruction (case, PC, what differs): `flush`, PC `0x08` (`li ra, 99`). After the taken `beqz` at `0x04` it is not flushed: it goes into EX and writes `ra = 99`. Only one instruction is removed instead of two. Jumps (`j` at `0x14`) still flush correctly.
- Root cause (file, signal): `rtl/torv_core.sv`, the ID/EX flush condition. It has an extra `id_ex_jump`, so ID/EX is cleared only for jumps, not for taken branches.
- Fix: remove `&& id_ex_jump` in the two lines (`flush && id_ex_jump && !stall_id_ex` → `flush && !stall_id_ex`).

### Bug 4 (bonus, idea is enough)

- What the regression says, and why: 33 / 33 PASS. The bug only shows when an instruction writes a non-zero value to `x0` and the instruction two places later uses `x0` as `rs2`. No test has this. `x0.S` checks `x0` right after the write and only with `bne x0, x0`.
- Root cause (file, signal): `rtl/torv_forwarding_unit.sv`, `forward_b`. The MEM/WB condition is missing `mem_wb_rd != 5'd0`, so a write to `x0` is forwarded.
- Your test, and its result with and without the bug: with bug 4 `[FAIL] TORV tohost signalled 0x02` (at 285 ns, fails at the last check). Without the bug `[PASS] TORV tohost signalled success`.

```asm
  .section .text.init
  .globl _start
_start:
  addi x1, x0, 5
  addi x0, x0, 123
  add  x2, x0, x1
  bne  x2, x1, fail
  addi x0, x0, 50
  add  x3, x1, x0
  bne  x3, x1, fail
  addi x0, x0, 77
  nop
  add  x4, x0, x1
  bne  x4, x1, fail
  addi x0, x0, 60
  nop
  add  x5, x1, x0
  bne  x5, x1, fail
pass:
  lui  x20, 0xF0000
  addi x21, x0, 1
  sw   x21, 0(x20)
1:
  jal  x0, 1b
fail:
  lui  x20, 0xF0000
  addi x21, x0, 2
  sw   x21, 0(x20)
1:
  jal  x0, 1b
```

## Notes

When the simulation aborts, `pc_trace.tsv` of the bad run is empty, so `diff` with the good trace shows nothing. I used the waveform (`--vcd`) instead to find the first wrong instruction.
