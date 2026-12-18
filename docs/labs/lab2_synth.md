# Lab 2 · Synthesis and pre-PnR timing

**Goal:** turn the TORV RTL into a gate-level netlist, read the synthesis and timing reports,
and explain the worst path of the design in your own words.
**Time:** about 6–8 hours. The tools need only 10–20 minutes of it; the rest is reading reports.
If you have never read a timing report, take your time in §3: everything after it uses it.
**Before you start:** Lab 1 is handed in, `./scripts/lab0_check.sh` ends with `Result: PASS`, and
`git switch main && git pull` brings you up to date.
**Hand in:** one pull request that adds `docs/labs/lab2/<your-github-username>.md`, filled in
from [`lab2/TEMPLATE.md`](lab2/TEMPLATE.md).

Read these first (about 45 minutes):

- [open_source_flow.md §5](../open_source_flow.md#5-synthesis-and-pre-pnr-timing): what
  `make -C librelane` runs, and where the outputs are.
- [librelane/constraints.sdc](../../librelane/constraints.sdc): all of it, it is short. These are
  the timing rules the design is checked against.
- [librelane/config.yaml](../../librelane/config.yaml): the comments explain each setting.
- [spec §7–§8](../../spec/RV32IM_Current_Implementation.md#7-execute-stage): the execute and
  memory stages. The worst path runs through them.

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
| Startpoint / endpoint | Where a timing path begins (flip-flop or input port) and ends (flip-flop or output port) |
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

4. **Fill in the QoR table.** `make qor` gives you the area and the slacks. The number of cells is
   in the synthesis report, and the slack, TNS and violation count per corner are in the STA
   summary:

   ```bash
   grep -E ' cells$|Chip area|sequential' librelane/runs/lab2_p*/*-yosys-synthesis/reports/stat.rpt
   less -S librelane/runs/lab2_p8/*-openroad-staprepnr/summary.rpt     # arrow keys to scroll, q to quit
   ```

   Make the terminal wide. The first five columns are about **hold** (worst slack, worst reg-to-reg
   slack, TNS, violations, of which reg-to-reg), the next five are the same for **setup**, and
   the last two are max cap and max slew violations. For the table you need the setup ones.

**Q1. Area against clock period.** Compare the area and the number of cells of the three runs.
Is this what you expected from a tighter clock? Check how far the similarity goes:

```bash
md5sum librelane/runs/lab2_p*/final/nl/torv_cpu.nl.v
```

Then explain it. The commands that Yosys gives to ABC, the program that picks the cells, are in
`librelane/runs/lab2_p8/*-yosys-synthesis/AREA_0.abc` and its constraints in `synthesis.abc.sdc`
in the same directory. Both are short. What information is missing there? So which tool in this
flow did use your `CLOCK_PERIOD`?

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
- How many of them are the register file (`u_rf`)? Check the number against
  [`torv_regfile.sv`](../../rtl/torv_regfile.sv): why is it not 32 × 32?
- There are almost a thousand `sg13g2_tiehi` cells (a constant 1). Look at one register file
  flip-flop in the netlist (`grep -m1 -B3 -A2 '\.Q(\\u_core\.u_rf\.' $N`). Which pin needs the
  constant, and why? Hint: compare the `always_ff` of `torv_regfile.sv` with any other one
  in `rtl/`.

## 3. Read a timing path

Pre-PnR timing is in `librelane/runs/<tag>/*-openroad-staprepnr/<corner>/`:

| File | What it is |
|------|------------|
| `max.rpt` | The 1000 worst **setup** paths in full detail, worst first |
| `min.rpt` | The same for **hold** |
| `violator_list.rpt` | One line per violating endpoint, with the kind of path. Only a title if nothing fails |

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
path  $SLOW/max.rpt <that number>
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

- Startpoint: which RTL register is it, and in which pipeline stage does it live?
- Endpoint: which port, on which bus, and what does it mean?
- How many cells are on the path (count the flip-flop too)?
- Split the arrival time into four or five pieces and say what each one does. The nets with a
  name, the cell types, and `torv_core.sv` tell you where you are. Good places to look:
  `ex_mem_fwd_data`, `fa_val`, `mem_addr_ex`, `torv_addr_decode.sv`, `torv_lsu.sv`. Which
  piece is the longest, and why does this kind of logic take long?
- One cell near the end of the longest piece is about three times slower than its neighbours. What
  is different about it? (Look at **Cap**, and at `set_load` in the SDC file.)
- In one sentence, as you would tell a colleague: which instruction, doing what, makes this path
  matter?

To look up what a cell on the path is connected to: `grep -A8 ' _<number>_ (' $N`.

**Q4. The I/O budget.**

- Write the required time as a sum: period, uncertainty, output delay. How many ns are left for
  TORV itself on this path?
- List the kinds of the worst paths: `paths $SLOW/max.rpt | head -80`. Find the first path that ends
  in a flip-flop (`_<number>_` after the arrow). What is its number and its slack?
- Why can a reg→reg path have *more* logic delay than path 1 and still have a better slack?
- Who decided the 2 ns, and what does it stand for? Without running anything: what would the
  slack of path 1 be with `set_output_delay 1.0`? And how small must the output delay
  be before a reg→reg path becomes the worst one?

Do not change `constraints.sdc`: timing that closes because the constraint was relaxed is not timing
closure. Real numbers for this budget come later, from the SoC around the core.

**Q5. Corners.**

- Give the worst setup slack and the worst hold slack for the three corners at 10 ns. Which corner is
  the worst for setup, which for hold, and why is it not the same one?
- Compare the **same** path at the three corners: find the path to `s_htrans[1]` with
  `paths $TYP/max.rpt | grep -- '-> s_htrans\[1\]'` (and `$FAST`), and compare the arrival times.
  How much slower is slow than fast?
- Your hold slack did not change between 10, 8 and 6 ns. Why?
- **(idea is enough)** At the fast corner another path is the worst one. Which one, and why does that
  kind of path not profit as much from fast cells?

**Q6. How fast can it go?** From your 10 ns run, calculate the shortest period without setup
violations at each corner, and the frequency in MHz. Check that it agrees with your 8 ns and 6 ns
runs. What would the frequency at the slow corner be if only reg→reg paths counted?

## 5. One experiment

Synthesis has many settings. Choose **one** row and keep everything else as it is, at 8 ns:

| Name | Extra argument | What it changes |
|------|----------------|-----------------|
| `delay1` | `-c SYNTH_STRATEGY="DELAY 1"` | ABC script that aims at speed instead of area |
| `delay4` | `-c SYNTH_STRATEGY="DELAY 4"` | Another speed script, from a different flow |
| `area3` | `-c SYNTH_STRATEGY="AREA 3"` | Another area script |
| `nobuf` | `-c SYNTH_ABC_BUFFERING=false` | No buffers on nets that drive many cells |
| `nobooth` | `-c SYNTH_MUL_BOOTH=false` | Plain array multiplier instead of Booth encoding |

1. **Write your guess first**: area up or down, slow-corner slack better or worse, and why.
2. Run it (1–4 minutes). Put the extra argument in **single quotes**:

   ```bash
   make -C librelane synth CLOCK_PERIOD=8 TAG=lab2_delay1 LL_ARGS='-c SYNTH_STRATEGY="DELAY 1"'
   ```

3. Compare with your `lab2_p8` run: area (also in %), cells, slack and TNS at the slow corner, and
   startpoint and endpoint of the worst path.

**Q7.** Was your guess right? Would you switch TORV to this setting? Say what you gain, what you pay,
and what you still do not know at this stage.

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
at the three corners.

- How much slack is lost at each corner, and how much area is added? Name two reasons from the
  table above.
- The flow also *repairs* timing between these two points. What does that tell you about the size
  of the effects?
- Your pre-PnR run meets 10 ns at all corners. Does the chip? What slack would you want to see here
  before you start a full run?

## 7. Hand in

```bash
git switch main && git pull
git switch -c docs/lab2-<your-github-username>
cp docs/labs/lab2/TEMPLATE.md docs/labs/lab2/<your-github-username>.md
# fill it in
git add docs/labs/lab2/<your-github-username>.md
git commit -m "docs(labs): add Lab 2 report for <your name>"
git push -u origin HEAD
gh pr create --fill
```

Short answers are fine: a number and one or two sentences. What counts is that they come from **your**
reports. Questions marked **(idea is enough)** are graded on the reasoning. Only your file must
change (`git status`): `librelane/runs/` is ignored by git, and your runs stay on your disk. Keep
`lab2_p10`, you will compare it with the full flow in Lab 3. Each run takes about 125 MB.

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
| `violator_list.rpt` has only a title | Nothing is violated at that corner |
| `Max fanout violations` is above 1000 | Expected before PnR: synthesis buffers nets to at most 10 loads, the cell library asks for 8. It is a soft limit |
| `[Checker.LintWarnings] 16 Lint warnings found` | Expected with the current RTL |
| The run stops halfway, no error | WSL was shut down or ran out of memory. Run it again; the tag is overwritten |
| Anything else | Post the command and the error in the ASIC Task Force Telegram topic |
