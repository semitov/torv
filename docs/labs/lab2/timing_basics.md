# Timing analysis with one real path

Background for [Lab 2](../lab2_synth.md), about 15 minutes. We take one short path out of TORV and
check its timing by hand, the way the tool does it. If you already know setup, hold and slack, skip to
[§6](#6-our-constraint-file).

## 1. The path

In Lab 1 you saw instructions move from ID/EX to EX/MEM, one stage per clock edge. Their PC + 4 moves
along with them. In the RTL this is one line:

```systemverilog
ex_mem_pc_p4 <= id_ex_pc_p4;
```

In the netlist, bit 3 of it looks like this:

![Flip-flop id_ex_pc_p4[3] drives an AND-OR-invert gate and an inverter, which drive flip-flop ex_mem_pc_p4[3]](img/real_path.svg)

The two gates between the flip-flops are there mainly for stalls: they choose between the new value from FF1
and the old value that FF2 already has. (The first gate also inverts the value, and the inverter turns it
back.)

At the clock edge, FF1 puts its value on Q. That takes 0.249 ns. The first gate adds 0.100 ns and the
inverter 0.060 ns. So the new value reaches FF2 **0.410 ns** after the clock edge. This is the
**arrival time**. (The last digit can differ by one, because the tool rounds only when it prints.)
All numbers here are for the slow corner, the slowest chip.

A path starts at the **clock pin** of a flip-flop, not at Q: the data leaves because of the clock edge, so
the delay from CLK to Q counts. It ends at the **D pin** of the next flip-flop.

**Where do the delays come from?** From the cell library of the PDK. They are not fixed numbers. A
cell is slower when it drives a bigger **load** (the capacitance of the wires and inputs behind it), when the edge at its input is slow (**slew**), and at
low voltage and high temperature (the **corner**).

## 2. Setup: is the data early enough?

FF1 sends the value at edge 1. FF2 captures it at the next edge, 10 ns later. A flip-flop cannot
capture a value that arrives at the very last moment. D must be stable a little before the edge: the
**setup time**, here 0.193 ns. We also keep 0.300 ns as a safety margin for the clock, the
**uncertainty**.

![Setup check to scale: the data arrives at 0.410 ns, it is required at 9.507 ns, the slack is 9.098 ns](img/setup_check.svg)

| | | ns |
|---|---|---|
| Clock period | | 10.000 |
| − uncertainty | | − 0.300 |
| − setup time | | − 0.193 |
| **Required time** | the latest moment that is still fine | **9.507** |
| − arrival time | | − 0.410 |
| **Setup slack** | required − arrival | **9.098** |

**Slack** is the time that is left over. Positive is good. Negative means the data comes too late: a setup
**violation**.

This path has 9 ns left, because it has only two gates. It would still work with a clock period of about
0.9 ns. But all flip-flops share one clock, so the path with the **smallest** slack decides how fast the
chip can run. That one is the **critical path**, and you look for it in Lab 2.

## 3. Hold: is the data not too early?

At edge 1 two things happen at once. FF1 sends the new value, and FF2 captures the **old** one. FF2 needs
the old value for a short moment after the edge: the **hold time**. If the new value is too fast, it
overwrites the old one while FF2 is still capturing it.

![Hold check, zoomed in on the first 0.5 ns: the old data must stay until 0.042 ns, the new data arrives at 0.385 ns, the slack is 0.344 ns](img/hold_check.svg)

| | | ns |
|---|---|---|
| Uncertainty for hold | | 0.100 |
| + hold time of this flip-flop | can be negative | − 0.058 |
| **Required time** | the new data must not come before this | **0.042** |
| Arrival time | | 0.385 |
| **Hold slack** | arrival − required | **0.344** |

A negative hold time means that D may already change slightly before the edge. With the margin of
0.100 ns, the check still asks for 0.042 ns after it.

Why is the arrival 0.385 here and 0.410 for setup? The delay of a gate depends a little on the direction of
the edge and on the values at its other inputs (here only the other inputs make the difference). For setup STA takes the **slowest** case, for hold the **fastest** one.
That keeps both checks on the safe side.

**Setup and hold are not equally dangerous.** The clock period is in the setup table, but not in the hold
table. If a chip has a setup violation, you can run it with a slower clock. If it has a hold violation, no
clock period helps. It must be fixed before tapeout.

**Skew.** We assumed that the clock reaches FF1 and FF2 at the same moment (an **ideal clock**). On the
real chip there is a difference, the skew. If the clock came to FF2 0.35 ns later than to FF1, this path
would fail its hold check. The uncertainty is our margin for effects like this,
and for jitter (small changes in the clock period).

## 4. Now do it for every path

Static timing analysis (STA) is this calculation for **every** path of the netlist. It does not simulate
anything and needs no test program. TORV has far too many paths to check by hand. There are four kinds:

![Four kinds of paths: input to flip-flop, flip-flop to flip-flop, flip-flop to output, input to output](img/path_kinds.svg)

| | Kind | Starts at | Ends at |
|---|---|---|---|
| 1 | input → flip-flop | input port | D pin |
| 2 | flip-flop → flip-flop | clock pin | D pin |
| 3 | flip-flop → output | clock pin | output port |
| 4 | input → output | input port | output port |

Where several paths meet at one gate, setup uses the one that arrives last.

Two numbers describe the result for the whole design:

- **Worst slack (WS):** the slack of the critical path. `make qor` prints it. The name **WNS** (worst
  *negative* slack) is also common; strictly, it is 0 when nothing fails.
- **Total negative slack (TNS):** the negative slacks of all failing endpoints added up. Is it close to
  the worst slack? Then only a few endpoints fail. Is it much larger? Then many do.

All this is repeated for each **corner**: a slow chip (low voltage, hot), a typical one and a fast one
(high voltage, cold). Every check must pass at every corner.

## 5. Paths that leave our block

For an output, the next flip-flop is in somebody else's block. We cannot see their logic, but it needs a
part of the same clock period. So we have to leave some time for their logic and for the setup time of their flip-flop:

![One clock period shared by our logic, slack, output delay and uncertainty](img/io_budget.svg)

This reserved time is the **output delay**. It takes the place of the setup time in the table of §2. For
an input it is the same idea at the other end: the **input delay** is the time that has already passed
when the signal reaches us.

## 6. Our constraint file

The tool cannot guess the clock period or the world outside. We write them in
`librelane/constraints.sdc`:

| Command | Meaning |
|---------|---------|
| `create_clock -period …` | The clock and its period |
| `set_clock_uncertainty -setup 0.3` | The safety margin of §2; `-hold 0.1` is the one of §3 |
| `set_output_delay -max 2.0` | Leave 2.0 ns for the block after our outputs |
| `set_input_delay -max 2.0` | Our inputs arrive up to 2.0 ns after the clock edge |
| the same with `-min 0.5` | The values for the hold check |
| `set_load 0.05` | Every output drives 0.05 pF |
| `set_input_transition 0.3` | Edges at our inputs take 0.3 ns |
| `set_false_path -from` reset | Do not check paths that start at the reset port |

The tool believes every line of this file. With a wrong constraint you get a clean report and a chip that
does not work.

## 7. What STA does not know

STA looks at the connections, not at what the program does. So it can report a **false path**: a path that
no signal can really travel along, because two conditions never happen together. `set_false_path` tells the
tool to ignore a path, but you must be sure that its delay does not matter. (For reset we use it on purpose:
reset timing is handled separately.) And STA does not
check that the logic is right: a design with perfect timing can still calculate wrong results. That is what
Lab 1 was for.

## Try it

After your first run in Lab 2, find the hold check of §3 in your own report:

```bash
grep -A32 '^Startpoint: _29646_' librelane/runs/lab2_p10/*-openroad-staprepnr/nom_slow_1p08V_125C/min.rpt
```

`_29646_` is FF1 and `_29505_` is FF2. Can you find the 0.385, the 0.042 and the slack?
(The setup check of this path is not in `max.rpt`. That file shows only the slowest path to each endpoint,
and the slowest path to FF2 starts at another flip-flop.)

## Read more (optional)

- [LibreLane: Achieving Timing Closure](https://librelane.readthedocs.io/en/latest/usage/timing_closure/index.html):
  more examples, and how to fix violations.
- [LibreLane: Timing Corners](https://librelane.readthedocs.io/en/latest/usage/timing_corners.html)
- [VLSI-DA tutorials: timing reports](https://vlsida.github.io/chip-tutorials/sta-reports.html) and
  [constraints](https://vlsida.github.io/chip-tutorials/sta-constraints.html): short and for beginners.
- [OpenSTA commands](https://opensta.readthedocs.io/en/latest/Commands/): the reference.
- G. De Micheli, *Synthesis and Optimization of Digital Circuits*, the reference book of the Polito course
  *Synthesis and Optimization of Digital Systems*: delay models, critical and false paths.
