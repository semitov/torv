# Lab 2 · <your name> (@<your-github-username>)

Copy this file to `docs/labs/lab2/<your-github-username>.md` and fill it in.
Guide: [../lab2_synth.md](../lab2_synth.md).

## Three clock periods

- Date and commit (`git log -1 --oneline`):
- LibreLane version, and how it runs (Docker image, other):
- My prediction for 6 ns, **before** running it (area, slow-corner setup slack):
- Was it right?

| | 10 ns | 8 ns | 6 ns |
|---|---|---|---|
| Cell area (µm²) | | | |
| Cells | | | |
| Setup WS slow / TNS / violations | | | |
| Setup WS typ / TNS / violations | | | |
| Setup WS fast / TNS / violations | | | |
| Hold WS (worst corner) | | | |

**Q1. Area against clock period**

- What changes between the three netlists:
- Why, and which tool used `CLOCK_PERIOD`:

## Synthesis report

**Q2. Where does the area go?**

- Flip-flops, and their share of the cell area:
- Flip-flops in the register file, and why not 32 × 32:
- Why there are so many `sg13g2_tiehi` cells:

## The worst path (10 ns, slow corner)

**Q3. Follow the path**

- Startpoint (cell, RTL register, pipeline stage):
- Endpoint (port, bus, meaning):
- Number of cells:

| Piece of the path | From–to (ns) | Delay (ns) | What it does |
|-------------------|--------------|------------|--------------|
| | | | |
| | | | |
| | | | |
| | | | |

- Longest piece, and why it takes long:
- The slow cell near its end, and why it is slow:
- In one sentence:

**Q4. The I/O budget**

- Required time as a sum, and what is left for TORV:
- First path that ends in a flip-flop (number, slack):
- Why it can have more logic delay and a better slack:
- Who decided the 2 ns, and what it stands for:
- Slack of path 1 with an output delay of 1.0 ns:
- Output delay at which a reg→reg path becomes the worst one:

**Q5. Corners**

| 10 ns | slow | typ | fast |
|---|---|---|---|
| Worst setup slack (ns) | | | |
| Worst hold slack (ns) | | | |
| Arrival time at `s_htrans[1]` (ns) | | | |

- Worst corner for setup and for hold, and why:
- Why the hold slack does not depend on the period:
- Worst path at the fast corner, and why it profits less from fast cells (idea is enough):

**Q6. How fast can it go?**

| | slow | typ | fast |
|---|---|---|---|
| Shortest period (ns) | | | |
| Frequency (MHz) | | | |

- Does it agree with the 8 ns and 6 ns runs?
- Slow corner, only reg→reg paths (MHz):

## Experiment

- Setting:
- My guess, **before** running it, and why:

| 8 ns, slow corner | `lab2_p8` | experiment |
|---|---|---|
| Cell area (µm², and %) | | |
| Cells | | |
| Setup WS (ns) | | |
| Setup TNS (ns) / violations | | |
| Worst path (start → end) | | |

**Q7. Would you switch TORV to this setting?**

## Pre-PnR and signoff

**Q8.**

| 10 ns | Pre-PnR (mine) | After the full flow (docs) | Difference |
|---|---|---|---|
| Cell area (µm²) | | | |
| Setup WS slow (ns) | | | |
| Setup WS typ (ns) | | | |
| Setup WS fast (ns) | | | |

- Two reasons for the difference:
- What the timing repair in the flow tells you:
- Does the chip meet 10 ns, and what slack I would want before a full run:

## Notes

Hours spent, and anything that was unclear in the guide, took you long, or that you would change.
