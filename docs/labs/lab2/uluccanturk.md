# Lab 2 · Uluç Cantürk (@uluccanturk)

Guide: [../lab2_synth.md](../lab2_synth.md).

## Three clock periods

- Date and commit (`git log -1 --oneline`): 2026-12-22 (6 ns run: 2026-12-23), 9383d6a docs(labs): add Lab 2 (synthesis and pre-PnR timing) (#16)
- LibreLane version, and how it runs (Lab 0 installs 3.0.16 with Docker): 3.0.16, with Docker (WSL2)
- My prediction for 6 ns, **before** running it (area, slow-corner setup slack): the area and the number of cells stay the same. The slow-corner slack gets worse.
- Was it right? Yes. The slow-corner slack went from -1.094 to -3.094 ns.

| | 10 ns | 8 ns | 6 ns |
|---|---|---|---|
| Cell area (µm²) | 239469 | 239469 | 239469 |
| Cells | 16389 | 16389 | 16389 |
| Setup WS slow (ns) / TNS (ns) | 0.906 / 0 | -1.094 / -21.24 | -3.094 / -581.4 |
| Setup WS typ (ns) | 3.353 | 1.353 | -0.647 |
| Setup WS fast (ns) | 4.659 | 2.659 | 0.659 |

**Q1. Area against clock period**

- What changes between the three netlists: nothing. They have the same md5sum.
- Why, and which step used `CLOCK_PERIOD`: the clock period is not in the ABC script or in its constraints, so synthesis does not know the target speed and always picks the same cells. Only the timing analysis (OpenSTA) used it: the signals arrive at the same time, but the deadline is 2 ns earlier.

## Synthesis report

**Q2. Where does the area go?**

- Flip-flops, and their share of the cell area: 1704 (`sg13g2_dfrbpq_1`), 34.86 % of the cell area.
- Flip-flops in the register file, and why not 32 × 32: 992 = 31 × 32. `x0` is always 0, so it needs no storage: the RTL declares `mem[31:1]`, and reading `x0` returns 0 directly.

## The worst path (10 ns, slow corner)

**Q3. Follow the path**

- Startpoint (RTL register, between which stages): `ex_mem_wb_sel[1]`, in the EX/MEM pipeline register (between EX and MEM).
- Endpoint (port, bus): `s_htrans[1]`, on the SBUS.

| Piece | Ends at (ns) | Delay (ns) |
|-------|--------------|------------|
| Flip-flop, clock to Q | 0.271 | 0.271 |
| Forwarding | 1.504 | 1.233 |
| Adder | 5.639 | 4.135 |
| Address decode | 6.475 | 0.836 |
| Output buffer | 6.794 | 0.319 |

- Longest piece, and why it is slow: the adder, 4.135 ns (61 % of the path). The carry passes from bit to bit through a long row of `o21ai` and `a21oi` gates, so the high bits wait for the low bits.
- Kind of instruction that calculates its address here: loads and stores (for example `lw`, `sw`): address = base register + immediate.

**Q4. The I/O budget**

- Required time as a sum, and what is left for TORV: 10 (period) - 0.3 (uncertainty) - 2.0 (output delay) = 7.7 ns for TORV. The signal arrives at 6.794 ns, so the slack is 0.906 ns.
- What the 2 ns stands for, measured or assumed: the time reserved for the block outside TORV that receives the signal. It is assumed: `constraints.sdc` calls it a generic budget.
- Slack of path 1 with an output delay of 1 ns: required time 8.7 ns, so 8.7 - 6.794 = 1.906 ns. The path is not faster, only the limit is looser.

**Q5. Corners**

| 10 ns | slow | typ | fast |
|---|---|---|---|
| Worst setup slack (ns) | 0.906 | 3.353 | 4.659 |
| Worst hold slack (ns) | 0.290 | 0.148 | 0.067 |

- Worst corner for setup and for hold, and why: setup is worst at slow, hold is worst at fast. Setup fails when the data comes too late, so slow cells are the problem. Hold fails when the new data comes too early, so fast cells are the problem.

**Q6. How fast can it go?**

| | slow | typ | fast |
|---|---|---|---|
| Shortest period (ns) | 9.094 | 6.647 | 5.341 |
| Frequency (MHz) | 110.0 | 150.4 | 187.2 |

- Does it agree with the 8 ns and 6 ns runs? Yes. The netlist is the same, so a 1 ns shorter period costs 1 ns of slack. At the slow corner: 8 + 1.094 = 9.094 and 6 + 3.094 = 9.094. At 6 ns typ fails (6 < 6.647) and fast still passes (6 > 5.341), as in the table.

## Experiment

- Setting: `delay1` (`SYNTH_STRATEGY="DELAY 1"`), at 8 ns
- My guess, **before** running it, and why: the area gets smaller. The slow-corner slack gets better, because this script aims at speed, so the signals should arrive earlier.

| 8 ns, slow corner | `lab2_p8` | experiment |
|---|---|---|
| Cell area (µm², and %) | 239469 | 290948 (+21.5 %) |
| Cells | 16389 | 21735 (+32.6 %) |
| Setup WS (ns) | -1.094 | -0.481 |

**Q7. Would you switch TORV to this setting?**

- Was my guess right: half. The slack got better, as I expected, but the area got bigger, not smaller. Faster logic needs more gates.
- What I gain, what I pay, and my decision: I gain 0.613 ns at the slow corner (shortest period 9.094 -> 8.481 ns, about 110 -> 118 MHz). I pay 21.5 % more area, and 8 ns is still not met. My decision: I would not switch, since we pay much more area for a small gain in speed, and the current setting already meets 10 ns.

## Pre-PnR and signoff

**Q8.**

| 10 ns | Pre-PnR (mine) | After the full flow (docs) | Difference |
|---|---|---|---|
| Cell area (µm²) | 239469 | 266700 | +27231 (+11.4 %) |
| Setup WS slow (ns) | 0.906 | -0.73 | -1.64 |
| Setup WS typ (ns) | 3.353 | 2.35 | -1.00 |
| Setup WS fast (ns) | 4.659 | 4.12 | -0.54 |

(The docs numbers are from the v0.6 RTL, so the RTL may not be exactly the same as mine.)

- Slack lost at the slow corner, and two reasons: about 1.64 ns. (1) Wires: pre-PnR they have no resistance and no capacitance, after routing they add delay. (2) Clock: pre-PnR it is ideal, after the full flow it is a real clock tree with delay and skew.
- Does the chip meet 10 ns after the full flow: not at the slow corner (-0.73 ns, 26 endpoints fail). It does at typ and fast.

## Notes

The hardest part for me was reading the reports in general.
