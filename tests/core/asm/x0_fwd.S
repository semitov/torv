# ==============================================================================
# x0_fwd.S - x0 is never forwarded: write a non-zero value to x0, then use x0
# as rs1 / rs2 from EX/MEM (next instruction) and from MEM/WB (after one nop)
# ==============================================================================
  .section .text.init
  .globl _start

_start:
  addi x1, x0, 5

  addi x0, x0, 123
  add  x2, x0, x1
  bne  x2, x1, fail

  addi x0, x0, 50
  add  x3, x1, x0
  bne  x3, x1, fail

  addi x0, x0, 77
  nop
  add  x4, x0, x1
  bne  x4, x1, fail

  addi x0, x0, 60
  nop
  add  x5, x1, x0
  bne  x5, x1, fail

pass:
  lui  x20, 0xF0000
  addi x21, x0, 1
  sw   x21, 0(x20)
1:
  jal  x0, 1b

fail:
  lui  x20, 0xF0000
  addi x21, x0, 2
  sw   x21, 0(x20)
1:
  jal  x0, 1b
