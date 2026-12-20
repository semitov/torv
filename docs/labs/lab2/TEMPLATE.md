# Lab 2 · <your name> (@<your-github-username>)

Copy this file to `docs/labs/lab2/<your-github-username>.md` and fill it in.
Guide: [../lab2_synth.md](../lab2_synth.md).

## Three clock periods

- Date and commit (`git log -1 --oneline`):
- LibreLane version, and how it runs (Lab 0 installs 3.0.16 with Docker):
- My prediction for 6 ns, **before** running it (area, slow-corner setup slack):
- Was it right?

| | 10 ns | 8 ns | 6 ns |
|---|---|---|---|
| Cell area (µm²) | | | |
| Cells | | | |
| Setup WS slow (ns) / TNS (ns) | | | |
| Setup WS typ (ns) | | | |
| Setup WS fast (ns) | | | |

**Q1. Area against clock period**

- What changes between the three netlists:
- Why, and which step used `CLOCK_PERIOD`:

## Synthesis report

**Q2. Where does the area go?**

- Flip-flops, and their share of the cell area:
- Flip-flops in the register file, and why not 32 × 32:

## The worst path (10 ns, slow corner)

**Q3. Follow the path**

- Startpoint (RTL register, between which stages):
- Endpoint (port, bus):

| Piece | Ends at (ns) | Delay (ns) |
|-------|--------------|------------|
| Flip-flop, clock to Q | | |
| Forwarding | | |
| Adder | | |
| Address decode | | |
| Output buffer | | |

- Longest piece, and why it is slow:
- Kind of instruction that calculates its address here:

**Q4. The I/O budget**

- Required time as a sum, and what is left for TORV:
- What the 2 ns stands for, measured or assumed:
- Slack of path 1 with an output delay of 1 ns:

**Q5. Corners**

| 10 ns | slow | typ | fast |
|---|---|---|---|
| Worst setup slack (ns) | | | |
| Worst hold slack (ns) | | | |

- Worst corner for setup and for hold, and why:

**Q6. How fast can it go?**

| | slow | typ | fast |
|---|---|---|---|
| Shortest period (ns) | | | |
| Frequency (MHz) | | | |

- Does it agree with the 8 ns and 6 ns runs?

## Experiment

- Setting:
- My guess, **before** running it, and why:

| 8 ns, slow corner | `lab2_p8` | experiment |
|---|---|---|
| Cell area (µm², and %) | | |
| Cells | | |
| Setup WS (ns) | | |

**Q7. Would you switch TORV to this setting?**

- Was my guess right:
- What I gain, what I pay, and my decision:

## Pre-PnR and signoff

**Q8.**

| 10 ns | Pre-PnR (mine) | After the full flow (docs) | Difference |
|---|---|---|---|
| Cell area (µm²) | | | |
| Setup WS slow (ns) | | | |
| Setup WS typ (ns) | | | |
| Setup WS fast (ns) | | | |

- Slack lost at the slow corner, and two reasons:
- Does the chip meet 10 ns after the full flow:

## Bonus (optional, at most two; delete the rest)

**B1. Constant cells**

**B2. One slow cell**

**B3. Inside the core**

**B4. The fast corner**

## Notes

Hours spent, and anything that was unclear in the guide, took you long, or that you would change.
