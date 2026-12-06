# Lab 1 · Mustafa Sezer Yılmaz (@QudurMSY)

Guide: [../lab1_sim.md](../lab1_sim.md).

## Regression

- Date and commit (`git log -1 --oneline`): 2026-12-06, `3951e6d docs(labs): add Lab 1 (simulation, regression and bug hunt) (#7)`
- Result (number of PASS lines in `summary.rpt`): 33/33 PASS

| Case | Cycles | Instr | IPC | Flush | Stall ID |
|------|--------|-------|-----|-------|----------|
| perf_alu_chain | 777 | 649 | 0.835 | 63 | 0 |
| perf_branch_loop | 648 | 392 | 0.605 | 127 | 0 |
| perf_loadstore_loop | 330 | 234 | 0.709 | 31 | 0 |
| perf_mul_loop | 122 | 74 | 0.607 | 15 | 16 |

## Pipeline

**Q1. Load-use** (screenshot in the PR description)

- Cycles `add` waits in ID: add stays in ID for 2 cycles so it waits 1 cycle (1 stall cycle)
- Hazard-unit outputs high while it waits: stall_pc_h, stall_if_id and bubble_id_ex are high while
  it waits, the bubble goes into EX
- `forward_a` / `forward_b` when `add` is in EX, and why: when add is in execute forward a and b are
  1 because lw's data is in mem/wb by then. not 2 because ex/mem only has the address of the load
  not the data, the data comes at the end of mem so the forwarding unit never forwards a load from
  ex/mem

**Q2. Forwarding without a stall**

- PC of an instruction with an operand from EX/MEM: every add gets ra from the add right before it
  so it comes from ex/mem (forward a = 2), for example pc 14
- PC of an instruction with an operand from MEM/WB: gp is written only once by li gp at pc 08, the
  add at pc 10 is 2 instructions after it so it gets gp from mem/wb (forward b = 1). pc 10 uses both
  at the same time (a = 2, b = 1)

**Q3. Taken branch**

- Cycles per iteration, and how you got it: 648 cycles 392 instructions 127 flush each loop is 2
  cycles and 1 cycle goes to comparison and 2 are flushed due to bnez
- What happens to the two instructions after `bne`: the 2 instructions after bnez (li gp at 14, bne
  at 18) are flushed if the branch is taken (loop goes on), otherwise (last iteration, loop ends)
  they are executed normally

**Q4. Multiply and divide**

- `MUL` cycles: perf_mul_loop has 16 mul and 16 stalls so 1 stall per mul, mul takes 2 cycles
- `DIV` cycles (about): muldiv has 207 stalls for 15 ops, 3 of them are mul (1 stall each) and 6 are
  divide by zero / overflow (1 stall each), so the 6 real divs take (207-9)/6 = 33 stalls, div takes
  about 34 cycles
- Signal that holds the front end: div_busy, both stall at if and id (stall_pc and stall_if_id)

**Q5. Bus wait state and flush** (idea is enough)

because bus stall has the highest priority in hazards, when bus is occupied nothing moves between
registers so the branch is still in id/ex and not in ex/mem yet. if flush happened then it would
clear the branch itself not the next instruction, so flush waits until bus stall is low and the
branch moves to ex/mem

**Q6. IPC and one idea to raise it**

branch loop 0.605 alu chain 0.835 hazard 0.833 smoke 0.759 branch prediction can improve ipc

## Bug hunt

### Bug 1

- Failing cases: except replay_ibus_store all fail (32 of 33)
- First wrong instruction (case, PC, what differs): smoke, bne sp,gp,fail at pc 0c. in the trace it
  shows one cycle later (125000 ps), pc goes to 50 (fail) instead of 18
- Root cause (file, signal): rtl/torv_forwarding_unit.sv, forward_b. it should be 2 but it is 0 when
  bne is in ex, so gp is read from the register file (old value 0) instead of ex/mem (8). 8 != 0 so
  bne jumps to fail
- Fix: forward_b must select ex/mem (2) when the instruction in ex/mem writes rs2. gp comes from li
  gp at 08 right before bne so it is in ex/mem, not mem/wb. the bug compares ex_mem_rd with
  id_ex_rs1 in the forward_b ex/mem condition, fix: `(ex_mem_rd == id_ex_rs1)` ->
  `(ex_mem_rd == id_ex_rs2)`

### Bug 2

- Failing cases: hazard and bus_mix_dbus_sbus (2 of 33)
- First wrong instruction (case, PC, what differs): hazard, sw s2,12(gp) at pc 74. lw s2 at 70 is
  right before it so sw has to wait 1 cycle in id (load-use), good one stalls at cycle 39 but bad
  one doesnt. the trace shows if and id, so it looks like 7c instead of 78 in if. sw goes on too
  early and stores the old s2 not the loaded one, then lw s3 at 78 reads that wrong value back
  (x19 = 0 instead of 2a) and bne s3,ra at 7c goes to fail (90) instead of pass
- Root cause (file, signal): rtl/torv_hazard_unit.sv, uses_rs2 (so load_use stays 0). store is
  removed from case list and drops to default which causes no stall
- Fix: making it stall if there will be raw error and forwarding isnt enough. line 51 should get
  OP_STORE: `OP_REG, OP_BR: uses_rs2 = 1'b1;` -> `OP_REG, OP_BR, OP_STORE: uses_rs2 = 1'b1;`

### Bug 3

- Failing cases: branch and compare_edges (2 of 33)
- First wrong instruction (case, PC, what differs): branch, j 68 (j fail) at pc 14. beq ra,sp at 10
  is taken (5 = 5) so j at 14 should be flushed, but it still goes into ex and jumps to 68 (fail).
  in the trace pc goes to 68 at 145000 ps instead of 1c
- Root cause (file, signal): rtl/torv_core.sv, id_ex_jump in the id/ex flush condition. it shouldnt
  check which control type it is and just clear if/id and id/ex. beq is a branch so id_ex_jump is 0
  and id/ex isnt cleared
- Fix: deleting it, same in 2 places: `flush && id_ex_jump && !stall_id_ex` ->
  `flush && !stall_id_ex` and `((flush && id_ex_jump) || bubble_id_ex) && !stall_id_ex` ->
  `(flush || bubble_id_ex) && !stall_id_ex`

### Bug 4 (bonus, idea is enough)

Not done.

## Notes

- GTKWave: with Verilator 5.054 the VCD has no `TOP` scope, so `docs/labs/lab1/pipeline.gtkw`
  (which uses `TOP.tb_torv_soc...` paths) loads no signals, only the red group titles.
