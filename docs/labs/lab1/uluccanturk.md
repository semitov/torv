# Lab 1 · Uluç Cantürk (@uluccanturk)

Guide: [../lab1_sim.md](../lab1_sim.md).

## Regression

- Date and commit (`git log -1 --oneline`): 2026-12-03, 3951e6d docs(labs): add Lab 1 (simulation, regression and bug hunt) (#7)
- Result (number of PASS lines in `summary.rpt`): 33

| Case | Cycles | Instr | IPC | Flush | Stall ID |
|------|--------|-------|-----|-------|----------|
| perf_alu_chain | 777 | 649 | 0.835 | 63 | 0 |
| perf_branch_loop | 648 | 392 | 0.605 | 127 | 0 |
| perf_loadstore_loop | 330 | 234 | 0.709 | 31 | 0 |
| perf_mul_loop | 122 | 74 | 0.607 | 15 | 16 |

## Pipeline

**Q1. Load-use** (screenshot in the PR description)

- Cycles `add` waits in ID: 1
- Hazard-unit outputs high while it waits: `stall_pc` (`stall_pc_h` in `torv_core`), `stall_if_id`, `bubble_id_ex`
- `forward_a` / `forward_b` when `add` is in EX, and why: both are `1` (MEM/WB). `add x4, x2, x2` reads `x2` twice, so both operands need the loaded value. After the one-cycle bubble, `lw` is in MEM/WB, where its data is ready. It is not `2`: EX/MEM holds the bubble at that moment, and for a load EX/MEM only has the address, not the data.

**Q2. Forwarding without a stall**

- PC of an instruction with an operand from EX/MEM: `0x10` (`forward_a = 2`: `x1` comes from the `add` at `0x0c`)
- PC of an instruction with an operand from MEM/WB: also `0x10`, first loop iteration (`forward_b = 1`: `x3` comes from the `addi` at `0x08`, two instructions earlier). At `0x14`, `forward_a = 2` and `forward_b = 0`: `x3` is already read from the register file, and `x1` is in both EX/MEM and MEM/WB, but EX/MEM has priority because it is newer.

**Q3. Taken branch**

- Cycles per iteration, and how you got it: 5 for a taken branch: 3 instructions + 2 lost cycles. 648/128 = 5.06 also includes the code outside the loop. The last iteration is not taken, so it costs 3.
- Where the extra cycles go: `bne` is resolved in EX, when two younger instructions are already in IF and ID. Both are thrown away, so each taken branch costs 2 cycles, although `flush` is high for only 1. Check: 392 instructions + 2 × 127 flushes = 646, plus 2 cycles at start-up = 648.
- What happens to the two instructions after `bne`: `0x14` (in ID) and `0x18` (in IF) are on the wrong path. `flush` turns them into bubbles, so they write nothing, and the next fetch is `0x08`.

**Q4. Multiply and divide**

- `MUL` cycles: 2 (1 stall cycle)
- `DIV` cycles (about): 34 in EX (33 stall cycles): 1 to start, 32 iterations (one bit each), 1 to deliver the result. Divide by zero and signed overflow take 2.
- Signal that holds the front end: `stall_if_id`, together with `stall_pc` (`stall_pc_h`). `stall_id_ex` keeps the instruction itself in EX. The cause is the hazard unit input `div_busy` (`md_stall`).

**Q5. Bus wait state and flush** (idea is enough)

While in bus wait state avoid clearing the data with flush. It can cause incomplete transaction or transfer loss.

**Q6. IPC and one idea to raise it**

- `perf_alu_chain` 0.835, `perf_loadstore_loop` 0.709, `perf_mul_loop` 0.607, `perf_branch_loop` 0.605.
- Lowest: `perf_branch_loop`. It has no stalls, only 127 taken branches that cost 2 cycles each (254 of 648 cycles).
- Idea: branch prediction in IF with a small branch target buffer. The loop branch is almost always taken, so the target could be fetched directly. With no penalty the IPC would be at most about 392 / (648 - 254) = 0.99.

## Bug hunt

### Bug 1

- Failing cases: almost all cases in the soc regression, only `replay_ibus_store` passed
- First wrong instruction (case, PC, what differs): `smoke`, PC = `0x0c` (`bne x2, x3, fail`). `forward_b` is 0 instead of 2, so the old `x3` (0) is compared with `x2` (8) instead of the new value 8. The branch is wrongly taken to `fail` (`0x50`).
- Root cause (file, signal): `rtl/torv_forwarding_unit.sv`, `forward_b`
- Fix: `ex_mem_rd == id_ex_rs2`

### Bug 2

- Failing cases: `hazard` and `bus_mix_dbus_sbus`
- First wrong instruction (case, PC, what differs): `hazard`, PC = `0x74`, the load-use stall is missed so `s2` is not yet updated when stored, causing the check at `0x7c` to fail
- Root cause (file, signal): `rtl/torv_hazard_unit.sv`, `uses_rs2`
- Fix: add `OP_STORE` to the `uses_rs2 = 1'b1` case in `rtl/torv_hazard_unit.sv`

### Bug 3

- Failing cases: `branch`, `compare_edges`, `flush`, `hazard`, `hazard_branch_mem_stall`
- First wrong instruction (case, PC, what differs): `flush`, PC = `0x8`, the wrong-path instruction at `0x8` is executed
- Root cause (file, signal): `rtl/torv_core.sv`, `flush` wrongly combined with `id_ex_jump`
- Fix: remove the `&& id_ex_jump` qualification from the flush conditions in `rtl/torv_core.sv`

### Bug 4 (bonus)

Not done.that you would change.
