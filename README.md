# Metafas16

A 16-bit single-cycle CPU in Verilog-2001 for the Xilinx MicroBlaze Development Kit, Spartan-3E 1600E Edition (XC3S1600E-4FG320). It is built with ISE 14.7 (XST, ISim, iMPACT). The host tools are plain C, C++ and bash.

## The CPU

- **Registers:** 16-bit. R0 always reads 0. R1-R5 are general purpose. R6 is SP, a separate stack register that only PUSH, POP and ADDSP change. R7 is LR, written only by JAL and `POP R7`. PC is 12 bits.
- **Memory:** a separate 256 x 16 instruction ROM and a 256 x 16 data RAM, both distributed RAM with asynchronous read.
- **Instructions:** 21, all in one clock cycle. Opcodes 0xE and 0xF are NOPs. There are no flags and no interrupts.
- **Write guard:** writes to R0 and R6 are silently dropped, and R7 is written only by JAL and POP.
- **Reset:** while `rst` is high only PC and SP change. Register and data-memory writes are gated with `ce & ~rst`, so the first instruction can't run during reset.

## Layout

| Folder | Contents |
|---|---|
| `rtl/` | one `.v` per module, plus `top_s3e1600.v` (board top) and `debounce.v` |
| `sim/` | testbenches and the `run_*.sh` drivers |
| `tools/` | C model, assembler, random program generator, state comparator |
| `programs/` | `sum`, `nested_call`, `protect`, `all_instr`, `demo_counter` (`.asm`) |
| `build/` | `build.sh`, `program.sh`, `top_s3e1600.ucf` |
| `scripts/` | `ise_env.sh` sets up ISE 14.7 (Linux, `/opt/Xilinx/14.7/ISE_DS`, or `ISE_DS=...`) |
| `vscode/` | global VS Code tasks and the status-bar extension (see below) |
| `docs/` | [Programmer's manual](docs/PROGRAMMERS_MANUAL.md): instruction set, buttons, switches and LEDs |

## Simulate

```bash
sim/run_sim.sh tb_alu                      # also: tb_regfile, tb_vectors (the 21 spec vectors)
sim/run_sim.sh tb_cpu programs/sum.asm     # run a program; state is compared with the C model
CYCLES=2000 DMEM=dmem.hex sim/run_sim.sh tb_cpu prog.hex
sim/run_random.sh 300                      # differential test, RTL vs C model; failing seeds go to sim/regress/
sim/run_postsynth.sh                       # post-synthesis simulation of the board top running demo_counter
sim/run_all.sh                             # everything above, with a summary table (RANDOM_N sets the seed count)
tools/test_tools.sh                        # host tools: spec vectors, programs, assembler errors
```

Every testbench ends with a single `RESULT: PASS` or `RESULT: FAIL <reason>` line, and the scripts exit non-zero on failure.

## Assemble

```bash
tools/build_tools.sh                       # builds tools/bin/{asm,metafas16_model,randprog,statecmp}
tools/bin/asm programs/sum.asm out.hex     # out.hex (256 words) and out.lst
tools/bin/metafas16_model out.hex --steps 1000 [--dmem d.hex] [--set R1=5 SP=0xFFFF PC=0x10] [--trace]
```

The assembler supports labels, `.org`, `.word` and the pseudo-instructions `NOP MOV CLR LI INC DEC NEG B BLT BGE CALL RET HALT PEEK`. `BLT` and `BGE` need a scratch register: `BLT R1, R2, label, t=R4`.

## Build and program the board

```bash
build/build.sh                             # demo_counter -> build/out/top_s3e1600.bit
build/build.sh --prog programs/foo.asm     # any other program (the ROM contents are part of the bitstream)
build/program.sh                           # download over the on-board USB JTAG with iMPACT
```

`build.sh` runs XST, ngdbuild, map, par, trce and bitgen, stops on the first error and prints a summary. The 25 MHz CPU clock comes from a DCM (50 MHz divided by 2). The 40 ns constraint is derived automatically.

### Board controls

| Control | Function |
|---|---|
| `BTN_SOUTH` | reset (CPU and run state); the CPU starts halted and slow |
| `BTN_WEST` | toggle run / halt |
| `BTN_EAST` | single step while halted |
| `BTN_NORTH` | toggle slow (about 2 Hz) / fast (25 MHz) |
| `SW[2:0]` | what the LEDs show: 0 = PC, 1-5 = R1-R5, 6 = SP, 7 = LR |
| `SW[3]` | 0 = low byte, 1 = high byte |
| 7-segment (external) | two hex digits showing R1 (low byte, or high byte with `SW[3]`); pins in the UCF, see the [manual](docs/PROGRAMMERS_MANUAL.md) |

The demo (`demo_counter.asm`) counts R1 upward. Press `BTN_WEST` to run, set `SW = 0001`, and the LEDs count at about 1 increment per second in slow mode.

Pins are from UG257 v1.1 Appendix B, checked against the Xilinx EDK board file `Xilinx_SP3E1600E_RevA`. `LED<0>` (D4, bank 0) really is `SSTL2_I` in both sources, and `LED<1>` shares its pin with the SPI flash chip select.

## VS Code

`vscode/install.sh` installs two global tasks, XST synthesize and ISim run (the open file is the top module or testbench). It also installs a small extension that adds Build (XST), Test (ISim) and Upload (iMPACT, runs `build/program.sh`) buttons to the status bar. It also keeps the ISE project (`Metafas16.xise`) in sync: new or deleted `.v` files in `rtl/`, `sim/` and the project root are added to or dropped from it (also runnable by hand: `ise-xise-sync`). Reload the VS Code window after installing.

## Verification results

| Check | Result |
|---|---|
| Host tools | 66 checks pass (`tools/test_tools.sh`) |
| `tb_alu` | 2602 checks, every funct x corner values and random pairs, including signed-compare overflow cases |
| `tb_regfile` | R0 and R6 behaviour, R7 only for JAL/POP, `ce` gating |
| `tb_vectors` | all 21 spec vectors, comparing the full state (PC, SP, R1-R5, R7, all of DMEM) |
| Programs | `sum`, `nested_call`, `protect` and `all_instr` match the spec values and the C model exactly |
| Random differential | 300 seeds x 2000 cycles, RTL vs C model, 0 mismatches (seed 1 is kept in `sim/regress/` as the regression for the reset bug) |
| Post-synthesis sim | `top_s3e1600` steps, runs fast and slow, halts and resets as expected |
| XST | 0 latches; IMEM is a 256x16 ROM, DMEM is distributed RAM, no block RAM, no multi-driven nets |
| Timing (`all_instr` build) | critical path 32.758 ns (PC -> IMEM -> register read -> ALU -> address mux -> DMEM -> write-back -> register), constraint 40 ns, slack 7.242 ns, about 30.5 MHz |
| Area (`all_instr` build) | 777 slices (5%), 1,407 4-input LUTs, 251 flip-flops, 1 DCM, 2 BUFG |

The timing and area figures come from `build/build.sh --prog programs/all_instr.asm`. The demo ROM is so small that XST removes most of the datapath, so use the `all_instr` figures when judging the design.

## Notes and limits

- **Reset gating:** the differential test found that the register file and data memory were written during reset. Registers and DMEM now only change when `ce & ~rst`.
- **ISE project file:** `Metafas16.xise` and its placeholder `top.v` come from the ISE GUI and are not used by `build.sh`.
- **Debounce power-up values:** `debounce.v` and `top_s3e1600.v` use declaration initial values (not `initial` blocks) for power-up state, because those flops have no reset.
- **Programming:** `build/program.sh` is untested without a board attached. It finds the XC3S1600E on the JTAG chain by parsing iMPACT's `Identify` output.
