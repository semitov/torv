# Lab 2 · Synthesis and pre-PnR timing

**Goal:** turn the TORV RTL into a gate-level netlist, read the synthesis and timing reports,
and explain the worst path of the design in your own words.
**Time:** about 5–7 hours for Q1–Q8, up to 8 if this is your first timing report. The tools need
only 10–20 minutes of it; the rest is reading reports. Take your time in §3: everything after it
uses it.
The bonus questions in §7 are optional: at most two of them, about one extra hour.
**Before you start:** Lab 1 is handed in, `./scripts/lab0_check.sh` ends with `Result: PASS`, and
`git switch main && git pull` brings you up to date.
**Hand in:** one pull request that adds `docs/labs/lab2/<your-github-username>.md`, filled in
from [`lab2/TEMPLATE.md`](lab2/TEMPLATE.md).

Read these first (about one hour):

- [lab2/timing_basics.md](lab2/timing_basics.md): setup, hold, slack and constraints in 15 minutes.
  Start here if timing analysis is new to you.
- [open_source_flow.md §5](../open_source_flow.md#5-synthesis-and-pre-pnr-timing): what
  `make -C librelane` runs, and where the outputs are.
- [librelane/constraints.sdc](../../librelane/constraints.sdc): all of it, it is short. These are
  the timing rules the design is checked against.
- [librelane/config.yaml](../../librelane/config.yaml): the comments explain each setting.
- [spec §5](../../spec/RV32IM_Current_Implementation.md#5-pipeline-registers) and
  [§9](../../spec/RV32IM_Current_Implementation.md#9-hazard-handling), first half: the pipeline
  registers, forwarding, and how a load or store address is made. The worst path runs through them.
  The two data buses, DBUS and SBUS, are in
  [§3.2](../../spec/RV32IM_Current_Implementation.md#32-dbus--sbus).

```text
 rtl/*.sv ──Yosys──► generic logic ──ABC──► netlist of SG13G2 cells ──OpenSTA──► slack per corner
             (synthesis)          (mapping)                            ▲
                                                 constraints.sdc ──────┤
                                                 cell timing (.lib) ───┘  slow / typ / fast

 Lab 2 stops here. No floorplan, no placement, no wires: that is Lab 3.
```

## Words you need

| Word | Meaning |
|------|---------|
| Standard cell | A ready-made gate or flip-flop of the PDK, e.g. `sg13g2_nand2_1` (2-input NAND, drive strength 1) |
| Startpoint / endpoint | Where a timing path begins (clock pin of a flip-flop, or input port) and ends (D pin of a flip-flop, or output port) |
| Arrival time | When the signal really gets to the endpoint |
| Required time | When it must be there at the latest (setup) |
| Slack | Setup: required − arrival. Negative = violation |
| WS / WNS | Worst slack: the slack of the worst path. (Strictly, WNS is 0 when nothing is violated; `make qor` prints the worst slack even when it is positive) |
| TNS | Total negative slack: the sum over all violating endpoints |
| Corner | One combination of process, voltage and temperature: `slow` (1.08 V, 125 °C), `typ` (1.20 V, 25 °C), `fast` (1.32 V, −40 °C) |
| reg→reg, reg→out, … | The kind of path: from a flip-flop to a flip-flop, from a flip-flop to an output port, … |

## 1. Three clock periods

In every new terminal, from the repository root. Use **bash**: if your shell is fish (the default on
CachyOS), type `bash` first.

```bash
cd ~/project/torv
source scripts/env.sh
make -C librelane check-env          # no error message means OK
```

Create your branch and your report now, so you can fill it in while you work:

```bash
git switch main && git pull
git switch -c docs/lab2-<your-github-username>
cp docs/labs/lab2/TEMPLATE.md docs/labs/lab2/<your-github-username>.md
git log -1 --oneline                 # the commit for your report
```

1. **Run 10 ns and 8 ns.** Each run takes about 1–3 minutes. `TAG` names the run directory,
   `librelane/runs/<TAG>/`; without different tags the second run overwrites the first.

   ```bash
   make -C librelane synth CLOCK_PERIOD=10 TAG=lab2_p10
   make -C librelane synth CLOCK_PERIOD=8  TAG=lab2_p8
   ```

   Each run ends with a QoR ("quality of results") summary. Print it again at any time with
   `make -C librelane qor TAG=lab2_p10`. Negative slack is a result, not a failed run.

2. **Predict 6 ns before you run it.** From the two results you have, write down in your report
   what you expect at 6 ns: cell area, and the worst setup slack at the slow corner.

3. **Run 6 ns** and compare with your prediction:

   ```bash
   make -C librelane synth CLOCK_PERIOD=6 TAG=lab2_p6
   ```

4. **Fill in the QoR table.** `make qor` gives you the slacks and the TNS (of the worst corner). Its
   number of violators adds up all corners, and you can ignore the power. The exact area and the
   number of cells are in the synthesis report:

   ```bash
   grep -E ' cells$|Chip area|sequential' librelane/runs/lab2_p*/*-yosys-synthesis/reports/stat.rpt
   ```

**Q1. Area against clock period.** Compare the area and the number of cells of the three runs.
Is this what you expected from a tighter clock? Check how far the similarity goes:

```bash
md5sum librelane/runs/lab2_p*/final/nl/torv_cpu.nl.v
```

Now find out why. Yosys calls a program named ABC to pick the cells. Open the script it gives to
ABC, `librelane/runs/lab2_p8/*-yosys-synthesis/AREA_0.abc`, and the constraints next to it,
`synthesis.abc.sdc`. Both are short. Is the clock period in there? So which step of the flow did use
your `CLOCK_PERIOD`: synthesis or timing analysis?

## 2. The synthesis report

```bash
less librelane/runs/lab2_p10/*-yosys-synthesis/reports/stat.rpt
```

One line per cell type: how many, their total area in µm², and the cell name. Yosys flattened the
hierarchy, so there is no line per module, but flip-flops keep the name of their RTL signal. This
counts the ones of the multiply/divide unit (`u_md`):

```bash
N=librelane/runs/lab2_p10/final/nl/torv_cpu.nl.v
grep -c '\.Q(\\u_core\.u_md\.' $N
```

**Q2. Where does the area go?**

- How many flip-flops (`sg13g2_dfrbpq_1`) are there, and what share of the cell area do they take?
- How many of them are the register file? Use the same `grep` with `u_rf` instead of `u_md`. Why is
  it not 32 × 32? ([`torv_regfile.sv`](../../rtl/torv_regfile.sv) tells you.)

## 3. Read a timing path

Pre-PnR timing is in `librelane/runs/<tag>/*-openroad-staprepnr/<corner>/`:

| File | What it is |
|------|------------|
| `max.rpt` | The worst **setup** path of each of the 1000 worst endpoints, in full detail, worst first |
| `min.rpt` | The same for **hold** |
| `violator_list.rpt` | One line per violating endpoint, with the kind of path. Only a title if nothing fails. It writes the startpoint as `/Q`; the path still starts at CLK, as `max.rpt` shows |

Two small helpers make `max.rpt` easier to use. Paste them into your terminal:

```bash
S=$(ls -d librelane/runs/lab2_p10/*-openroad-staprepnr)
SLOW=$S/nom_slow_1p08V_125C; TYP=$S/nom_typ_1p20V_25C; FAST=$S/nom_fast_1p32V_m40C

# list the paths of a report:  number  slack  startpoint -> endpoint
paths() { awk '/^Startpoint/{n++; s=$2} /^Endpoint/{e=$2} /slack/{print n, $1, s, "->", e}' "$1"; }
# print path number N of a report
path()  { awk -v k="$2" '/^Startpoint/{n++} n==k' "$1"; }

paths $SLOW/max.rpt | head -5        # the five worst setup paths
path  $SLOW/max.rpt 1 | less -S      # the worst one in detail
```

Start with the easiest path of the design, one buffer between an input and an output:

```bash
paths $SLOW/max.rpt | grep 'i_hready -> i_htrans'      # prints its number first
path  $SLOW/max.rpt 771                                # use the number you got
```

Shortened, with notes on the right:

```text
Startpoint: i_hready (input port clocked by CLK)
Endpoint: i_htrans[1] (output port clocked by CLK)

Fanout     Cap     Slew    Delay     Time   Description
                           0.000    0.000   clock CLK (rise edge)
                           2.000    2.000 ^ input external delay        ← set_input_delay: the block outside
     2   0.004    0.300    0.000    2.000 ^ i_hready (in)
                  0.300    0.000    2.000 ^ _30796_/A (sg13g2_buf_1)    ← wire to the cell input: 0 ns
     1   0.050    0.327    0.402    2.402 ^ _30796_/X (sg13g2_buf_1)    ← the cell itself: 0.402 ns
                                            i_htrans[1] (net)
                                    2.402   data arrival time

                          10.000   10.000   clock CLK (rise edge)       ← CLOCK_PERIOD
                           0.000   10.000   clock network delay (ideal) ← no clock tree yet
                          -0.300    9.700   clock uncertainty           ← set_clock_uncertainty -setup
                          -2.000    7.700   output external delay       ← set_output_delay: the block outside
                                    7.700   data required time

                                    5.298   slack (MET)                 = 7.700 − 2.402
```

- **Cap** is the load the cell drives (pF) and **Slew** how long its output edge takes (ns). A big
  load gives a slow edge and a large delay.
- `^` is a rising edge, `v` a falling one.
- `_30796_` is a cell that synthesis created. Logic cells lose their RTL names, but nets that come
  straight from a flip-flop keep theirs. To find out which register a flip-flop is, look it up in
  the netlist; its `.Q(...)` is the RTL signal:

  ```bash
  grep -A5 '_28216_ (' $N              # example: .Q(\u_core.u_md.iter_r[5] )
  ```

Cell numbers such as `_28216_` are the same for everyone with the same commit and the LibreLane
Docker image. With another Yosys version, or after an RTL change, they are different: always take
them from your own report.

## 4. The worst path

Work with the **10 ns run at the slow corner** and path number 1.

**Q3. Follow the path.**

- Startpoint: which RTL register is it, and between which two pipeline stages does it sit? (The
  path then runs through the logic of the stage before it. That is forwarding: the older instruction
  hands its result back to the younger one.)
- Endpoint: which output port is it, and on which bus?
- The path has five pieces. Read the **Time** at the end of each piece and fill in the table. For a
  net such as `d_haddr[29]`, the time is on the line above the net name.

  | Piece | Ends at |
  |-------|---------|
  | Flip-flop, clock to Q | `/Q` of the startpoint |
  | Forwarding: pick the newest value of the base register | `_14576_/X` |
  | Adder: base register + immediate = address | `d_haddr[29]` |
  | Address decode: which bus is it for? | `_15235_/X` |
  | Output buffer | the endpoint |

  (If your cell numbers are different, `_14576_` is the last buffer before the long row of `o21ai`
  and `a21oi` cells, and `_15235_` is the last cell before the output buffer.)

  Which piece takes the longest, and why is that kind of logic slow? (The `o21ai` and `a21oi`
  cells are small AND-OR gates. Here they pass the carry from one bit to the next.)
- What kind of instruction calculates its address in this adder?

To look up what a cell on the path is connected to: `grep -A8 ' _<number>_ (' $N`.

**Q4. The I/O budget.**

- Write the required time as a sum: period, uncertainty, output delay. How many ns are left for
  TORV itself on this path?
- What does the 2 ns stand for, and did we measure it or assume it? (See `constraints.sdc`.)
- Without running anything: what would the slack of path 1 be with an output delay of 1 ns?

Do not change `constraints.sdc`: timing that closes because the constraint was relaxed is not timing
closure.

**Q5. Corners.** Give the worst setup slack and the worst hold slack for the three corners at 10 ns.
Which corner is the worst for setup, which for hold, and why is it not the same one? All corners are in
one table:

```bash
less -S librelane/runs/lab2_p10/*-openroad-staprepnr/summary.rpt    # arrow keys to scroll, q to quit
```

The first column of numbers is the worst **hold** slack, the sixth is the worst **setup** slack.

**Q6. How fast can it go?** From your 10 ns run, calculate the shortest period without setup
violations at each corner, and the frequency in MHz. (You saw in Q1 what happens to the netlist. So what
does a 1 ns shorter period do to the slack?) Check that it agrees with your 8 ns and 6 ns
runs.

## 5. One experiment

Synthesis has many settings. Choose **one** row and keep everything else as it is, at 8 ns:

| Name | Extra argument | What it changes |
|------|----------------|-----------------|
| `delay1` | `-c SYNTH_STRATEGY="DELAY 1"` | ABC script that aims at speed instead of area |
| `delay4` | `-c SYNTH_STRATEGY="DELAY 4"` | Another speed script, from a different flow |
| `area3` | `-c SYNTH_STRATEGY="AREA 3"` | An area script, from the same other flow as `delay4` |

1. **Write your guess first**: area up or down, slow-corner slack better or worse, and why. A wrong
   guess is fine.
2. Run it (1–4 minutes). Put the extra argument in **single quotes**:

   ```bash
   make -C librelane synth CLOCK_PERIOD=8 TAG=lab2_delay1 LL_ARGS='-c SYNTH_STRATEGY="DELAY 1"'
   ```

3. Compare with your `lab2_p8` run: area (also in %), cells, and slack at the slow corner.

   ```bash
   grep -E ' cells$|Chip area' librelane/runs/lab2_delay1/*-yosys-synthesis/reports/stat.rpt
   make -C librelane qor TAG=lab2_delay1
   ```

**Q7.** Was your guess right? Would you switch TORV to this setting? Say what you gain and what you
pay.

If someone in the group already took your row, take another one: together the reports then show the
whole table. Do not commit a change to `config.yaml`; choosing settings for the real design is Lab 4.

## 6. Pre-PnR is an estimate

What you have is a netlist without a chip around it. These parts of the timing are missing or only
assumed:

| | Pre-PnR (this lab) | Signoff (after Lab 3) |
|---|---|---|
| Wires | None: no resistance, no capacitance, 0 ns | Extracted from the routed layout |
| Clock | Ideal: reaches every flip-flop at the same time | Real clock tree, with its delay and skew |
| Netlist | As it came out of synthesis | Plus clock buffers, resized cells, timing repair, antenna diodes |
| Area | Sum of the cells | Cells, plus the empty space the router needs: die area and utilization |
| Hold | Almost meaningless: no skew | Must be clean at every corner |

So use pre-PnR numbers to **compare** two versions of the same design, in minutes. Never use them to
say that a chip works at some frequency.

**Q8.** [open_source_flow.md §6](../open_source_flow.md#6-rtl-to-gds-and-signoff) has the table
*Results at 10 ns* after the full flow. Put your 10 ns numbers next to it: cell area and setup slack
at the three corners. (The docs list the corners in a different order.)

- How much slack is lost at the slow corner? Name two reasons from the table above.
- Your pre-PnR run meets 10 ns at all corners. Does the chip after the full flow?

## 7. Bonus (optional)

Lab 2 is complete without this section. If you want more, choose **one or two** questions, not all
of them, and stop after about an hour: an idea with a reason is enough.

- **B1. Constant cells.** There are almost a thousand `sg13g2_tiehi` cells (a constant 1). Look at
  one register file flip-flop: `grep -m1 -B3 -A2 '\.Q(\\u_core\.u_rf\.' $N`. Which pin needs the
  constant, and why? Hint: compare the `always_ff` of `torv_regfile.sv` with another one in `rtl/`.
- **B2. One slow cell.** On path 1, the last cell of the adder is three to six times slower than the
  other cells of the adder. What is different about it? Look at **Cap**, and at `set_load` in the SDC file.
- **B3. Inside the core.** In `paths $SLOW/max.rpt | head -80`, find the first path that ends in a
  flip-flop (`_<number>_` after the arrow). Why does it have a better slack than path 1, although
  its signal arrives later? What would the maximum frequency be if only such paths counted?
- **B4. The fast corner.** Which path is the worst one in `$FAST/max.rpt`? Why does it not profit as
  much from fast cells as path 1 does?

## 8. Hand in

When your report is filled in:

```bash
git status                           # only your file
git add docs/labs/lab2/<your-github-username>.md
git commit -m "docs(labs): add Lab 2 report for <your name>"
git push -u origin HEAD
gh pr create --fill
```

Short answers are fine: a number and one or two sentences. What counts is that they come from **your**
reports. Only your file must change (`git status`): `librelane/runs/` is ignored by git, and your
runs stay on your disk. Keep `lab2_p10`, you will compare it with the full flow in Lab 3. Each run
takes about 125 MB.

You are done with Lab 2 when your pull request is merged. Next is Lab 3: the full flow, from
this netlist to a layout.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `ERROR: docker is not usable by …` | Docker is not running or you are not in the `docker` group: [Lab 0 troubleshooting](lab0_setup.md#troubleshooting) |
| `ERROR: no LibreLane venv at …`, or `ihp-sg13g2 not found under PDK_ROOT` | You installed them somewhere else. Add `LIBRELANE_VENV=<path>` or `PDK_ROOT=<path>` to the `make` command, or set it in `scripts/env.local.sh` |
| LibreLane cannot find files, or `Permission denied` inside the container | The repository must be under `$HOME`. On Fedora, SELinux may block the container: ask in the topic before you turn anything off |
| `qor.py: no …/metrics.json` | That `TAG` has no finished run: wrong tag, or the run stopped. `ls librelane/runs`, then run it again |
| Two runs show the same clock period | Same `TAG` twice. `make qor` prints the tag and the period of the run |
| A run with `SYNTH_STRATEGY` fails at once | The quotes. Copy the line exactly: single quotes outside, double quotes inside |
| `paths: command not found`, or `$SLOW` is empty | New terminal: paste the helpers of §3 again (and `N=…` from §2), from the repository root, in bash |
| `max.rpt` has a line `clock reconvergence pessimism` that is not in the example | It is 0 in this lab, ignore it |
| `violator_list.rpt` has only a title | Nothing is violated at that corner |
| `Max fanout violations` is above 1000 | Expected before PnR: synthesis buffers nets to at most 10 loads, the cell library asks for 8. It is a soft limit |
| `[Checker.LintWarnings] 16 Lint warnings found` | Expected with the current RTL |
| The run stops halfway, no error | WSL was shut down or ran out of memory. Run it again; the tag is overwritten |
| Anything else | Post the command and the error in the ASIC Task Force Telegram topic |
