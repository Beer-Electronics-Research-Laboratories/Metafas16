# Metafas16 Programmer's Manual

How to write programs for the Metafas16 CPU, load them on the Spartan-3E 1600E board, and use the buttons, switches and LEDs to run them and read the results.

## 1. Quick start

```bash
build/build.sh --prog programs/sum.asm      # assemble, synthesize, place and route, make the bitstream
build/program.sh                            # download it over USB with iMPACT
```

On the board:

1. Press **BTN_SOUTH** once. This resets the CPU. It starts halted, in slow mode.
2. Set the switches to `0000`. The LEDs show the low byte of the PC.
3. Press **BTN_EAST** to run one instruction. Watch the PC change.
4. Press **BTN_WEST** to let the program run. Press **BTN_NORTH** for fast mode.
5. Set the switches to `0010` to see R2.

The program is part of the bitstream. To change the program you must build and download again.

## 2. The board controls

The buttons are debounced (about 21 ms). The switches are only synchronized to the clock. A button acts when you press it, not when you release it. Only BTN_SOUTH acts for as long as you hold it.

### Buttons

| Button | What it does |
|---|---|
| **BTN_SOUTH** | **Reset.** While held, the PC and SP are set to 0, and the CPU is halted and set to slow mode. Registers and data memory are *not* cleared. |
| **BTN_WEST** | **Run / halt toggle.** Halted becomes running, running becomes halted. |
| **BTN_EAST** | **Single step.** Runs exactly one instruction. It works only while halted. While running it does nothing. |
| **BTN_NORTH** | **Slow / fast toggle.** Slow is 2 instructions per second. Fast is 25 million per second. |

States after reset: halted, slow. The CPU never runs until you press WEST or EAST.

The reset also holds while the clock circuit (DCM) is still locking after power-up or download. The CPU then starts by itself in the same halted, slow state.

### Switches

The switches choose what the LEDs show. Slide a switch up (toward HIGH) for 1. SW3 is on the left and SW0 on the right.

| SW2 SW1 SW0 | Value shown | Width |
|---|---|---|
| `000` | PC | 12 bits |
| `001` | R1 | 16 bits |
| `010` | R2 | 16 bits |
| `011` | R3 | 16 bits |
| `100` | R4 | 16 bits |
| `101` | R5 | 16 bits |
| `110` | SP (stack pointer) | 16 bits |
| `111` | R7 (LR, the link register) | 16 bits |

| SW3 | LEDs show |
|---|---|
| 0 | the **low** byte, bits 7..0 |
| 1 | the **high** byte, bits 15..8 |

The switches are read live, so you can change them while the program runs. R0 is always 0 and has no switch setting.

### LEDs

There are 8 LEDs. **LED7 is on the left and is the most significant bit. LED0 is on the right and is the least significant bit.** A lit LED is a 1.

```
 LED7 LED6 LED5 LED4 LED3 LED2 LED1 LED0
  128   64   32   16    8    4    2    1      <- value of each LED
```

The LEDs only show a value you pick with the switches. There is no separate "running" light. To tell whether the CPU is running, watch the PC (`SW = 0000`) or a counting register.

### 7-segment display (R1)

The MicroBlaze board has no 7-segment display of its own. The design drives an external two-digit, common-cathode display that you wire to FPGA pins. It always shows **R1**, whatever the switches say, as two hex digits (for example `3F`):

- SW3 = 0 shows R1 bits 7..0, SW3 = 1 shows R1 bits 15..8. This is the same byte the LEDs show for R1.
- The two digits are lit one at a time, about 380 times a second, so they look steady.
- Signals and pins (the same as your `vhdl_learing_VGA` project, listed in `build/top_s3e1600.ucf`):

| Signal | Pin | Meaning |
|---|---|---|
| `seven_seg<0>` ... `<7>` | F7, A6, D5, B4, A4, E7, B6, C5 | segments a, b, c, d, e, f, g, DP (1 = lit) |
| `digit_1` | D7 | 1 = low hex digit (R1 bits 3..0) is enabled |
| `digit_2` | C7 | 1 = high hex digit (R1 bits 7..4) is enabled |

### Reading a 16-bit value

You need two readings: SW3 = 0 for the low byte, then SW3 = 1 for the high byte.

Example: R2 holds `0x1234`.

| Switches | LEDs | Read as |
|---|---|---|
| `0010` | `0011 0100` | low byte `0x34` |
| `1010` | `0001 0010` | high byte `0x12` |

### Reading the PC

The PC is 12 bits, but programs live in a 256-word ROM, so you will normally see only the low byte (`SW = 0000`). With `SW = 1000` the LEDs show PC[11:8] in LED3..LED0, and LED7..LED4 are 0.

### Single stepping the demo

`demo_counter.asm` is the default program:

```
loop:   ADDI R1, R1, 1
        J    loop
```

1. Press BTN_SOUTH. Set the switches to `0001` (R1, low byte). The LEDs show 0.
2. Press BTN_EAST. R1 becomes 1. Press it again: 2, and so on.
3. Set `0000` to see the PC move between 0 and 1 as you step.
4. Press BTN_WEST. The LEDs now count about once per second. Each count takes two instructions, which is one second at 2 instructions per second.
5. Press BTN_NORTH. The count is now far too fast to see, so the low LEDs look half lit. Press BTN_WEST to halt, then read the value.

### Reading memory

There is no way to show data memory on the LEDs directly. Load the value into a register first, then halt:

```
        LW   R3, 0x10(R0)     ; R3 = M[0x10]
        HALT
```

Then set the switches to `0011` to read R3. Use a final `HALT` so the CPU stops at a known place.

### Halting from a program

The CPU has no halt instruction. `HALT` is a jump to itself (`J .`). The PC stops changing, and the LEDs keep showing the final values. The simulator and the C model treat "PC did not change" as the end of a program. Pressing BTN_WEST also stops the CPU, but at an unpredictable place when running fast.

### Things to know before you trust the LEDs

- **Reset does not clear registers or memory.** Only PC and SP go to 0. After downloading a bitstream everything starts at 0, but after a BTN_SOUTH reset in the middle of a run, R1-R5, R7 and the data memory keep their old values. Initialize everything your program uses.
- **The slow tick free-runs.** It is not restarted by BTN_WEST. The first instruction after BTN_WEST can come up to half a second later.
- **Fast mode runs at 25 MHz.** The longest signal path needs 32.8 ns, which fits in the 40 ns clock period, so the CPU is safe at this speed.
- **LED1 shares its pin with the SPI flash chip select.** LED0 uses the `SSTL2_I` I/O standard. Both are as in the board manual.

## 3. Programmer's model

| Item | Description |
|---|---|
| Registers | R0 reads 0, writes are ignored. R1-R5 general purpose. R6 is SP, changed only by PUSH, POP and ADDSP. R7 is LR, written only by JAL and `POP R7`. All 16 bits. |
| PC | 12 bits. Reset value 0. Instruction fetch uses PC[7:0], so the ROM is 256 words and addresses wrap. |
| Instruction ROM | 256 x 16, filled from the program at build time. |
| Data RAM | 256 x 16, addressed by the low 8 bits of the computed address (`M[0]`-`M[255]`). |
| Stack | Grows down. SP starts at 0. PUSH subtracts 1 first, so the first PUSH writes `M[0xFF]`. The stack and your data share the same RAM. Keep data in low addresses and the stack high. |
| Timing | Every instruction takes one clock. |
| Flags / interrupts | None. |

Writes to R0 or R6 are dropped. R7 is written only by JAL/CALL and `POP R7`. The assembler rejects a destination outside R1-R5 for ordinary instructions.

## 4. Instruction set

There are 21 instructions. `imm6` is a signed 6-bit number (-32..31). Opcodes `0xE` and `0xF` do nothing (NOP).

### Formats

```
R-type  [15:12]=0   [11:9]=rd  [8:6]=rs  [5:3]=rt  [2:0]=funct
I-type  [15:12]=op  [11:9]=ra  [8:6]=rb  [5:0]=imm6
U-type  [15:12]=op  [11:9]=rd  [7:0]=imm8
J-type  [15:12]=op  [11:0]=address
```

### Table

| Instruction | Opcode | Meaning |
|---|---|---|
| `ADD rd, rs, rt` | 0 / f0 | `rd = rs + rt` |
| `SUB rd, rs, rt` | 0 / f1 | `rd = rs - rt` |
| `AND rd, rs, rt` | 0 / f2 | `rd = rs & rt` |
| `OR rd, rs, rt` | 0 / f3 | `rd = rs \| rt` |
| `XOR rd, rs, rt` | 0 / f4 | `rd = rs ^ rt` |
| `SLT rd, rs, rt` | 0 / f5 | `rd = 1` if `rs < rt` (signed), else 0 |
| `SLL rd, rs, rt` | 0 / f6 | `rd = rs << rt[3:0]` |
| `SRL rd, rs, rt` | 0 / f7 | `rd = rs >> rt[3:0]` (logical) |
| `ADDI ra, rb, imm6` | 1 | `ra = rb + imm6` |
| `LW ra, imm6(rb)` | 2 | `ra = M[(rb + imm6) & 0xFF]` |
| `SW ra, imm6(rb)` | 3 | `M[(rb + imm6) & 0xFF] = ra` |
| `BEQ ra, rb, label` | 4 | if `ra == rb`: `PC = PC + 1 + offset` |
| `BNE ra, rb, label` | 5 | if `ra != rb`: `PC = PC + 1 + offset` |
| `LUI rd, imm8` | 6 | `rd[15:8] = imm8`, low byte unchanged |
| `LLI rd, imm8` | 7 | `rd[7:0] = imm8`, high byte unchanged |
| `J addr` | 8 | `PC = addr` |
| `JAL addr` | 9 | `R7 = PC + 1`, `PC = addr` |
| `JR rs` | A | `PC = rs[11:0]` |
| `PUSH ra` | B | `SP = SP - 1`, `M[SP & 0xFF] = ra` |
| `POP rd` | C | `rd = M[SP & 0xFF]`, `SP = SP + 1` (rd may be R7) |
| `ADDSP imm6` | D | `SP = SP + imm6` |

Branch offsets are -32..31 words from the instruction after the branch. In assembly you write a label and the assembler computes it. A number is taken as the raw offset.

### Pseudo-instructions

| Pseudo | Becomes | Words |
|---|---|---|
| `NOP` | `0x0000` (it does nothing, R0 = R0 + R0) | 1 |
| `MOV rd, rs` | `ADDI rd, rs, 0` | 1 |
| `CLR rd` | `ADD rd, R0, R0` | 1 |
| `INC rd` / `DEC rd` | `ADDI rd, rd, +1` / `-1` | 1 |
| `NEG rd, rs` | `SUB rd, R0, rs` | 1 |
| `LI rd, value` | `LLI` then `LUI` (any 16-bit value) | 2 |
| `B label` | `BEQ R0, R0, label` (always taken) | 1 |
| `BLT ra, rb, label, t=Rn` | `SLT Rn, ra, rb` then `BNE Rn, R0, label` | 2 |
| `BGE ra, rb, label, t=Rn` | `SLT Rn, ra, rb` then `BEQ Rn, R0, label` | 2 |
| `CALL addr` | `JAL addr` | 1 |
| `RET` | `JR R7` | 1 |
| `HALT` | `J .` (jump to itself) | 1 |
| `PEEK rd, imm6` | `LW rd, imm6(SP)` (read the stack without popping) | 1 |

`BLT` and `BGE` destroy their scratch register `t` (R1-R5). Name it every time.

Register names: `R0`-`R7`, plus `SP` for R6 and `LR` for R7. Numbers can be decimal or `0x` hex.

## 5. Assembler

```bash
tools/build_tools.sh                          # once; builds tools/bin/asm and tools/bin/metafas16_model
tools/bin/asm prog.asm prog.hex               # also writes prog.lst, the listing
tools/bin/metafas16_model prog.hex --steps 1000 --trace
```

- One statement per line. Comments start with `;`. Labels end with `:`.
- `.org N` moves the assembly address. `.word v, ...` stores raw 16-bit words. `.` means the current address.
- The program must fit in 256 words. Branches reach only -32..31 words, so use `J` for far jumps.
- Errors name the line and say what is wrong, for example `immediate 40 out of range -32..31`.

The C model is the reference. Run your program in the model before you build for the board: `--trace` prints one line per instruction with every register and memory word that changed, and the dump at the end shows the final state. The model stops when the PC stops changing.

## 6. Worked examples

### Sum 10 + 9 + ... + 1

```
        ADDI R1, R0, 10
        CLR  R2
loop:   ADD  R2, R2, R1
        ADDI R1, R1, -1
        BNE  R1, R0, loop
        SW   R2, 0(R0)
        HALT
```

The C model gives R2 = `0x0037` and stops at PC `0x006`. On the board: press BTN_WEST. The program halts by itself. `SW = 0000` shows 6, and `SW = 0010` shows `0011 0111`, which is 0x37 = 55.

### A function call with the link register

From `programs/nested_call.asm`. `CALL` overwrites R7, so a function that calls another saves LR on the stack first:

```
        CALL outer
        SW   R1, 0(R0)      ; R1 = 3
halt:   J    halt
        .org 4
outer:  PUSH LR
        ADDI R1, R1, 1
        CALL inner
        POP  LR
        RET
        .org 0xA
inner:  ADDI R1, R1, 2
        RET
```

Step through it with BTN_EAST. Use `SW = 0110` to watch SP (its low byte goes from `0x00` to `0xFF` at the PUSH and back to `0x00` at the POP) and `SW = 0111` to watch LR (1 after the first CALL, 7 after the second, back to 1 after the POP).

### Loading a 16-bit constant

```
        LI   R1, 0xBEEF    ; two words: LLI R1, 0xEF then LUI R1, 0xBE
```

Then `SW = 0001` shows `0xEF` and `SW = 1001` shows `0xBE`.

## 7. Workflow cheat sheet

| I want to... | Do this |
|---|---|
| Try a program without the board | `sim/run_sim.sh tb_cpu prog.asm` (compares the RTL with the C model) |
| Check against the model | `tools/bin/metafas16_model prog.hex --trace` |
| Build a bitstream | `build/build.sh --prog prog.asm` (result: `build/out/top_s3e1600.bit`) |
| Download to the board | `build/program.sh`, or the VS Code **Upload** button |
| Start the program over | BTN_SOUTH (but registers and memory keep their old values) |
| Watch it instruction by instruction | halted, BTN_EAST, and choose a register with the switches |
| See the final answer | end with `HALT`, then read the register with the switches |

## 8. Limits

- A program has at most 256 words, and data RAM has 256 words. The stack and your data share the RAM.
- No byte access, no multiply or divide, and no flags: compare with `SLT`, `BEQ`, `BNE`.
- Shifts use only the low 4 bits of the shift amount, so shifting by 16 or more wraps.
- `build/program.sh` was written from the iMPACT documentation. It has not been tried on a real board yet.
