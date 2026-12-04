# Lab 1 · <uluc canturk> (@<uluccanturk>)

Copy this file to `docs/labs/lab1/<your-github-username>.md` and fill it in.
Guide: [../lab1_sim.md](../lab1_sim.md).

## Regression

- Date and commit (`git log -1 --oneline`):
- Result (33):

| Case | Cycles | Instr | IPC | Flush | Stall ID |
|------|--------|-------|-----|-------|----------|
| perf_alu_chain |777 |649 |0.835 |63 |0 |
| perf_branch_loop |648 |392 |0.605 |127 |0 |
| perf_loadstore_loop |330 |234 |0.709 |31 |0 |
| perf_mul_loop | 122|74 |0.67 |15 |16|

## Pipeline

**Q1. Load-use** (screenshot in the PR description)

- Cycles `add` waits in ID:1
- Hazard-unit outputs high while it waits:stall_if_id  bubble_id_ex
- `forward_a` / `forward_b` when `add` is in EX, and why:add advences into EX after 1 cycle forward_a and forward_b forwards the loaded value instead of reading a stale from register file.

**Q2. Forwarding without a stall**

- PC of an instruction with an operand from EX/MEM:0x10
- PC of an instruction with an operand from MEM/WB:0x14

**Q3. Taken branch**

- Cycles per iteration, and how you got it:cycles/128=5.06
- What happens to the two instructions after `bne`:wrong commands get stopped with flush 

**Q4. Multiply and divide**

- `MUL` cycles:2
- `DIV` cycles (about):32
- Signal that holds the front end:16

**Q5. Bus wait state and flush** (idea is enough)
while in bus wait state avoid clearing the data with flush. It can cause incomplete transaction or transfer loss
**Q6. IPC and one idea to raise it**
Instr/cycles reducing flushes
## Bug hunt

### Bug 1

- Failing cases:almost all cases in soc regression only replay_ibus_store passed
- First wrong instruction (case, PC, what differs):smoke,EX/MEM,wrong operand value in EX
- Root cause (file, signal):rtl/torv_forwarding_unit.sv,forward_b
- Fix:ex_mem_rd == id_ex_rs2

### Bug 2

- Failing cases:hazard and bus_mix_dbus_sbus
- First wrong instruction (case, PC, what differs):hazard, PC = 0x74,he load-use stall is missed so s2 is not yet updated when stored, causing the check at 0x7c
- Root cause (file, signal):rtl/torv_hazard_unit.sv,  uses_rs2
- Fix:OP_STORE to the uses_rs2 = 1'b1 case in rtl/torv_hazard_unit.sv

### Bug 3

- Failing cases:branch, compare_edges, flush, and hazard_branch_mem_stall
- First wrong instruction (case, PC, what differs):flush, PC = 0x8,the wrong-path instruction at 0x8
- Root cause (file, signal):rtl/torv_core.sv,flush id_ex_jump
- Fix:emove the && id_ex_jump qualification from the flush conditions in rtl/torv_core.sv

### Bug 4 (bonus, idea is enough)

- What the regression says, and why:Custom test bug4_fwd_memread fails,because a load instruction in EX/MEM is treated as eligible for 2'b10 forwarding before its loaded data is ready in MEM/WB
- Root cause (file, signal):rtl/torv_forwarding_unit.sv,forward_a and ex_mem_memread
- Your test, and its result with and without the bug:fails with the bug present, and prints TORV SoC test passed: bug4_fwd_memread without the bug.

```asm
```

## Notes

Anything that was unclear in the guide, took you long, or that you would change.
