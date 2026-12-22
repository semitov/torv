# Lab 2 · Jiujiuyi Gao (@SKT-Karina411)

Guide: [../lab2_synth.md](../lab2_synth.md).

## Three clock periods

- Date and commit (`git log -1 --oneline`): 2026-12-22, `9383d6a docs(labs): add Lab 2 (synthesis and pre-PnR timing) (#16)`
- LibreLane version, and how it runs (Lab 0 installs 3.0.16 with Docker): 3.0.16, with Docker
- My prediction for 6 ns, **before** running it (area, slow-corner setup slack): the same area as 10 ns and 8 ns (239469 µm²), and slow-corner setup slack −3.094 ns (2 ns less than at 8 ns).
- Was it right? Yes, both numbers are exactly right.

| | 10 ns | 8 ns | 6 ns |
|---|---|---|---|
| Cell area (µm²) | 239469.1 | 239469.1 | 239469.1 |
| Cells | 16389 | 16389 | 16389 |
| Setup WS slow (ns) / TNS (ns) | 0.906 / 0 | −1.094 / −21.24 | −3.094 / −581.4 |
| Setup WS typ (ns) | 3.353 | 1.353 | −0.647 |
| Setup WS fast (ns) | 4.659 | 2.659 | 0.659 |

**Q1. Area against clock period**

- What changes between the three netlists: nothing. Area and cells are the same, and the three netlists have the same md5sum.
- Why, and which step used `CLOCK_PERIOD`: `AREA_0.abc` and `synthesis.abc.sdc` have no clock period. The SDC only has `set_driving_cell` and `set_load`. So synthesis does not see `CLOCK_PERIOD`. Only timing analysis (STA) uses it.

## Synthesis report

**Q2. Where does the area go?**

- Flip-flops, and their share of the cell area: 1704 `sg13g2_dfrbpq_1`, 83476.9 µm², 34.86% of the cell area.
- Flip-flops in the register file, and why not 32 × 32: 992. The register file is `mem[31:1]`, so x0 is not stored. 31 × 32 = 992.

## The worst path (10 ns, slow corner)

**Q3. Follow the path**

- Startpoint (RTL register, between which stages): `_29567_` = `u_core.ex_mem_wb_sel[1]`, in the EX/MEM register (between EX and MEM).
- Endpoint (port, bus): `s_htrans[1]`, an output of SBUS.

| Piece | Ends at (ns) | Delay (ns) |
|-------|--------------|------------|
| Flip-flop, clock to Q | 0.271 | 0.271 |
| Forwarding | 1.504 | 1.233 |
| Adder | 5.639 | 4.135 |
| Address decode | 6.475 | 0.836 |
| Output buffer | 6.794 | 0.319 |

- Longest piece, and why it is slow: the adder (4.135 ns). The carry goes from one bit to the next through a long row of `o21ai` and `a21oi` cells, so the delays add up.
- Kind of instruction that calculates its address here: loads and stores (address = base register + immediate).

**Q4. The I/O budget**

- Required time as a sum, and what is left for TORV: 10 − 0.3 − 2.0 = 7.7 ns. TORV has 7.7 ns on this path, and it uses 6.794 ns.
- What the 2 ns stands for, measured or assumed: a generic budget for the AHB slaves outside the core (SRAM, peripherals). It is assumed, not measured (comment in `constraints.sdc`).
- Slack of path 1 with an output delay of 1 ns: 0.906 + 1 = 1.906 ns.

**Q5. Corners**

| 10 ns | slow | typ | fast |
|---|---|---|---|
| Worst setup slack (ns) | 0.906 | 3.353 | 4.659 |
| Worst hold slack (ns) | 0.290 | 0.148 | 0.067 |

- Worst corner for setup and for hold, and why: setup is worst at slow, because the cells are slowest and the data comes late. Hold is worst at fast, because the cells are fastest and the new data comes too early.

**Q6. How fast can it go?**

The netlist does not change, so 1 ns shorter period gives 1 ns less slack. Shortest period = 10 − slack.

| | slow | typ | fast |
|---|---|---|---|
| Shortest period (ns) | 9.094 | 6.647 | 5.341 |
| Frequency (MHz) | 110.0 | 150.4 | 187.2 |

- Does it agree with the 8 ns and 6 ns runs? Yes. 8 ns slow: 8 + 1.094 = 9.094. 6 ns typ: 6 + 0.647 = 6.647. 6 ns fast: 6 − 0.659 = 5.341.

## Experiment

- Setting: `delay1` (`SYNTH_STRATEGY="DELAY 1"`)
- My guess, **before** running it, and why: Area goes up and the slow-corner slack gets better. A delay script uses bigger and more complex gates. They need fewer logic levels, so the path is faster, but the area is bigger.

| 8 ns, slow corner | `lab2_p8` | experiment |
|---|---|---|
| Cell area (µm², and %) | 239469.1 | 290947.8 (+21.5%) |
| Cells | 16389 | 21735 |
| Setup WS (ns) | −1.094 | −0.481 |

**Q7. Would you switch TORV to this setting?**

- Was my guess right: Yes.
- What I gain, what I pay, and my decision: DELAY 1 gives 0.61 ns more slack at the slow corner, but the area is 21.5% bigger. I would not switch, because the area is tight and TORV already meets 10 ns.

## Pre-PnR and signoff

**Q8.**

| 10 ns | Pre-PnR (mine) | After the full flow (docs) | Difference |
|---|---|---|---|
| Cell area (µm²) | 239469 | 266.7k | +27.2k (+11.4%) |
| Setup WS slow (ns) | 0.906 | −0.73 | −1.64 |
| Setup WS typ (ns) | 3.353 | 2.35 | −1.00 |
| Setup WS fast (ns) | 4.659 | 4.12 | −0.54 |

- Slack lost at the slow corner, and two reasons: 1.64 ns. After routing the wires have resistance and capacitance (pre-PnR they are 0 ns). The clock is a real clock tree with delay and skew, not an ideal clock.
- Does the chip meet 10 ns after the full flow: No, the slow corner is −0.73 ns (26 endpoints).

## Bonus (optional, at most two; delete the rest)

**B1. Constant cells**

The register file `always_ff` has no reset (only `posedge clk`), but the library flip-flop `sg13g2_dfrbpq_1` always has a `RESET_B` pin. So `RESET_B` is tied to 1 with a `tiehi` cell. There are 992 register file flip-flops and 998 `tiehi` cells.

## Notes

Hours spent: about 6, for reading the guide and timing_basics.md to understand the lab, and for running the tools and reading the reports.

The docs table in Q8 is from the v0.6 RTL, and my run uses newer RTL, so the comparison is only approximate.
