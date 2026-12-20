# Timing analysis in 15 minutes

Background for [Lab 2](../lab2_synth.md). If you already know setup, hold and slack, skip to
[§6](#6-our-constraint-file).

## 1. What static timing analysis does

A chip works at a given clock if every signal arrives in time, at every flip-flop, for every input.
Simulation cannot prove that: it only checks the inputs you tried. **Static timing analysis (STA)**
simulates nothing. It adds up the delays along every path of the netlist and compares the result
with a limit.

It needs three things:

| Input | What it says | In our flow |
|-------|--------------|-------------|
| Netlist | Which cells there are and how they are connected | From Yosys |
| Cell library (`.lib`) | How slow each cell is | From the IHP PDK, one file per corner |
| Constraints (`.sdc`) | How fast the clock is, and what happens outside the block | `librelane/constraints.sdc` |

STA checks timing, not function. A design with perfect timing can still calculate the wrong result.
That is what Lab 1 was for.

## 2. Timing paths

STA cuts the design into paths. A path starts at a flip-flop or an input port, goes through
combinational logic, and ends at the next flip-flop or an output port. So there are four kinds:

```text
              ┌───────────────────── our block ──────────────────────┐
              │            ┌────┐              ┌────┐                │
  input ──────┼─► logic ──►│ FF ├──► logic ───►│ FF ├──► logic ──────┼─► output
              │  in→reg    └────┘   reg→reg    └────┘   reg→out      │
              │                                                      │
  input ──────┼────────────────────► logic ──────────────────────────┼─► output
              │                     in→out                           │
              └──────────────────────────────────────────────────────┘
```

The path with the smallest slack (§4) is the **critical path**. It limits the clock.

**Where the delay comes from.** The delay of a cell is not a fixed number. It depends on:

- the **load**: the more cells and wire it has to drive, the slower it is;
- the **input slew**: a slow edge at the input makes the cell slower;
- the **corner**: process, voltage and temperature.

The library has tables for this, and STA looks up every cell. Wires add delay too, but before
placement nobody knows how long they are.

## 3. Setup and hold

A flip-flop copies its input D at the clock edge. D must be stable for a short time before the edge
(**setup time**) and after it (**hold time**).

```text
  clock   ____|‾‾‾‾‾‾|______|‾‾‾‾‾‾|____
              ^             ^
           launch        capture
           (edge 1)      (edge 2)

  D       ‾‾‾‾‾‾‾‾‾‾\__/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾
            old data  │   new data
                      └─ must be stable before edge 2 (setup),
                         and must not arrive too soon after edge 1 (hold)
```

| | Setup | Hold |
|---|---|---|
| Question | Is the **slowest** path fast enough? | Is the **fastest** path slow enough? |
| Compared with | The **next** clock edge | The **same** clock edge |
| Also called | max delay analysis, `max.rpt` | min delay analysis, `min.rpt` |
| If it fails | The chip still works with a slower clock | The chip does not work at any clock |

That last row is why a hold violation is never accepted at tapeout.

## 4. Arrival, required, slack

- **Arrival time:** when the signal really gets there. Go forward and add the delays. If a cell has
  several inputs, setup takes the **latest** one.
- **Required time:** the latest moment that is still fine. For a flip-flop:
  period − setup time − uncertainty.
- **Slack = required − arrival** (for setup). Positive: time left. Negative: too late.

A small example (these numbers are invented, not from TORV). Period 2.0 ns, setup time 0.2 ns, uncertainty 0.1 ns:

```text
  FF1 ──(0.3)──► gate A (0.5) ──┐
                                ├──► gate C (0.6) ──► FF3
  FF2 ──(0.3)──► gate B (0.4) ──┘
```

| Step | Calculation | ns |
|------|-------------|----|
| Arrival after A | 0.3 + 0.5 | 0.8 |
| Arrival after B | 0.3 + 0.4 | 0.7 |
| Arrival after C | max(0.8, 0.7) + 0.6 | 1.4 |
| Required at FF3 | 2.0 − 0.2 − 0.1 | 1.7 |
| **Slack** | 1.7 − 1.4 | **+0.3** |

The critical path is FF1 → A → C → FF3. Making B faster changes nothing. Now make the period 1.6 ns:
the arrival stays 1.4, the required time becomes 1.3, and the slack is **−0.1 ns**, a violation.

For **hold** it is the other way round: take the **earliest** arrival, and
slack = arrival − (hold time + uncertainty).

Two numbers summarise a whole design:

- **WNS** (worst negative slack): how bad is the worst path?
- **TNS** (total negative slack): the sum over all endpoints that fail. A bad WNS with a small TNS is
  one local problem. A large TNS means that many paths are too slow.

## 5. The clock and the corners

**Skew.** On a real chip the clock does not reach all flip-flops at the same moment. The difference is
the skew, and it can help or hurt a path. Before the clock tree exists, STA uses an **ideal clock**:
it arrives everywhere at time 0. The **clock uncertainty** is a margin for what we cannot know yet, such
as skew and jitter.

**Corners.** The same chip is slower when it is hot and the voltage is low, and every chip is made
a little differently. So STA runs several times, with a library for each corner. Every check must pass
at **every** corner, not only at the typical one.

## 6. Our constraint file

These are the important lines of `librelane/constraints.sdc`:

| Command | Meaning |
|---------|---------|
| `create_clock -period …` | The clock and its period |
| `set_input_delay -max 2.0` | Inputs arrive up to 2.0 ns after the clock edge: the block outside needs that time |
| `set_output_delay -max 2.0` | The block outside needs our outputs 2.0 ns before the next edge |
| `set_clock_uncertainty -setup 0.3` | Margin: every setup check gets 0.3 ns less |
| `set_load 0.05` | Every output port drives 0.05 pF |
| `set_false_path -from` reset | Do not check paths that start at the reset port |

A path from an input or to an output is only partly ours, so it has to share the clock period with
the outside:

```text
  reg→out, one clock period:
  |◄──── our logic ────►|◄─ slack ─►|◄─ output delay ─►|◄─ uncertainty ─►|
  edge 1                                                             edge 2
```

The tool believes every line of this file. A wrong constraint gives a clean report and a chip that
does not work.

## 7. What STA does not know

STA looks at the connections, not at what the logic does. It can report a path that no real program
ever uses, because two conditions never happen together. This is called a **false path**. You can tell
the tool to ignore one with `set_false_path`, but only if you can prove that it is false.

## Read more (optional)

- [LibreLane: Achieving Timing Closure](https://librelane.readthedocs.io/en/latest/usage/timing_closure/index.html):
  setup, hold, example reports and how to fix violations, for the tool we use.
- [LibreLane: Timing Corners](https://librelane.readthedocs.io/en/latest/usage/timing_corners.html)
- [VLSI-DA tutorials: timing reports](https://vlsida.github.io/chip-tutorials/sta-reports.html) and
  [constraints](https://vlsida.github.io/chip-tutorials/sta-constraints.html): short and for beginners.
- [OpenSTA commands](https://opensta.readthedocs.io/en/latest/Commands/): the reference for every SDC
  command.
- G. De Micheli, *Synthesis and Optimization of Digital Circuits*: delay models, critical and false
  paths. It is the reference book of the Polito course *Synthesis and Optimization of Digital Systems*.
