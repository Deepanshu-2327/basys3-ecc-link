# basys3-ecc-link

![simulate](https://github.com/Deepanshu-2327/basys3-ecc-link/actions/workflows/simulate.yml/badge.svg)

An error-correcting serial link built in Verilog and running on a Basys3 FPGA (Xilinx Artix-7).

You set a 4-bit command on the switches and press a button. The board encodes the command as an 8-bit
SECDED (extended Hamming (8,4)) codeword and flips any bits you choose to mimic a noisy channel. It then
shifts the word out one bit at a time over a single wire, receives it again, and decodes it. A one-bit
error is corrected and the command still runs. A two-bit error is detected and the frame is thrown away.
The accepted command drives an LED pattern (off, on, alternate or chase), and three status LEDs show
how the last frame was classified.

Built by **Deepanshu Yadav and Abhishek Kumar** as the lab sequence of COL2015 (Digital Logic and
System Design), IIT Delhi, Semester I 2026–27, under Prof. Rijurekha Sen.

<p align="center"><img src="docs/board_6d.jpg" width="380" alt="Basys3 board running the link"></p>

## Data path

```mermaid
flowchart LR
    BTN[BTNC button] --> COND[synchronizer<br/>debouncer<br/>edge detector]
    COND -- one-cycle press --> TX
    SW[SW3-0 command] --> ENC[SECDED<br/>encoder]
    ENC --> XOR((XOR))
    MASK[SW11-4 error mask] --> XOR
    XOR --> TX[serial TX<br/>FSM + shift reg]
    TX -- 1 wire --> RX[serial RX<br/>FSM + shift reg]
    RX --> DEC[SECDED<br/>decoder]
    DEC -- command_valid --> LED[LED controller]
    DEC --> STAT[status flip-flops]
    TICK[tick generator] -.bit_tick.-> TX
    TICK -.bit_tick.-> RX
    XOR -.monitor.-> HD[Hamming distance<br/>= error weight]
    ENC -.monitor.-> HD
```

The whole design runs on the single 100 MHz board clock with synchronous reset. Slower timing (bit
periods, debounce interval, animation steps) comes from one-cycle enable pulses, never from divided clocks.
Every counter width is computed from its parameter with `$clog2`. The same RTL therefore simulates
with 4-cycle bits and runs on the board with 10,000,000-cycle bits.

### Codeword

| position | 8 | 7 | 6 | 5 | 4 | 3 | 2 | 1 |
|---|---|---|---|---|---|---|---|---|
| bit | p0 | d0 | d1 | d2 | p4 | d3 | p2 | p1 |

`p1`, `p2` and `p4` are even parity over positions {1,3,5,7}, {2,3,6,7} and {4,5,6,7}. `p0` is even
parity over all eight bits. The receiver computes a 3-bit syndrome `S` and an overall parity bit `P`:

| S | P | meaning |
|---|---|---|
| 0 | 0 | no error |
| ≠0 | 1 | single error at position S, flipped back |
| 0 | 1 | single error in p0, flipped back |
| ≠0 | 0 | two errors, frame rejected (`data_valid = 0`) |

### Frame

The line idles high. One frame is a start bit (0), the 8 codeword bits LSB first, and a stop bit (1),
each lasting one `bit_tick` period. The receiver samples only on `bit_tick`. A low stop bit raises
`frame_error` and leaves the last good word untouched.

| TX FSM | RX FSM |
|---|---|
| <img src="docs/tx_fsm.jpg" width="400"> | <img src="docs/rx_fsm.jpg" width="400"> |

## Layout

```
rtl/
  arith/   half/full adders, 2- and 3-bit ripple adders, comparators, hamming_distance8
  ecc/     secded_encoder, secded_decoder, secded_system (encoder + error mask + decoder)
  input/   synchronizer, debouncer, edge_detector, button_conditioner, press_counter
  link/    tick_generator, serial_tx8, serial_rx8, protected_transmitter/receiver, serial_loopback
  app/     led_controller
boards/    Basys3 top levels + .xdc constraints, one folder per board demo
tb/        self-checking testbenches
scripts/   run_tests.sh, runs every testbench with Icarus Verilog
```

`hamming_distance8` is purely structural. The population count is a tree of half adders and 2- and
3-bit ripple adders built from our own full adder. The equality and ≤ comparators are written as gate
equations, with no `+`, `==` or `<=` anywhere in that module tree. The same module is reused,
unchanged, as the error-weight monitor in the SECDED system and the transmitter.

## Board demos

| folder | top | what it shows |
|---|---|---|
| `boards/01_gates` | `AND_gate` | AND, OR and NOT gates on switches and LEDs (first Vivado flow) |
| `boards/02_digit` | `segment_display` | priority decoder from 10 switches to one 7-segment digit |
| `boards/04_hamming_board` | `basys3_wrapper` | two 8-bit operands loaded through a mux into registers; distance on the display, difference on LEDs |
| `boards/05_secded_board` | `wrapper` | SECDED error injection: input, output (dash if rejected), syndrome and error weight on the 4 digits |
| `boards/06_link_board` | `lab6d_top` | the full serial link above |

The `lab6d_top` pin map: SW3–0 command, SW11–4 error mask, BTNC send, BTNU reset, LED7–0 pattern,
LED10 serial line, LED11 TX busy, LED12 RX busy, LED13/14/15 last frame clean / corrected / rejected.
Board parameters: 1,000,000-cycle debounce (10 ms), 10,000,000 cycles per bit (a 1 s frame, slow
enough to watch on LED10) and a 25,000,000-cycle animation step (0.25 s).

## Verification

Every testbench checks itself and prints a PASS/FAIL summary. Expected values come from reference
models written inside the testbench, never from the design under test.

| testbench | what it covers | result |
|---|---|---|
| `tb_hamming_distance8` | all 65,536 operand pairs × 6 thresholds | 393,216 / 393,216 |
| `tb_secded_system` | 16 data words × (no error + 8 single + 28 double errors) | 592 / 592 |
| `tb_button_conditioner` | exact N+2 latency, N−1 glitch rejected, bouncing press/release, long hold, reset mid-count | PASS |
| `tb_protected_transmitter` | frame order and timing, start on a tick, start while busy, reset in each bit, run at 4, 7 and 16 cycles per bit | PASS |
| `tb_serial_loopback` | 16 clean, 32 single-error and 56 double-error frames, framing error, chaining, reset | PASS |
| `tb_serial_loopback_full` | see below, run at 2, 4, 7 and 16 cycles per bit | 799 frames, 0 failures per run |
| `tb_lab6d_top` | whole board: bouncing long press sends one frame, then all six demo steps | PASS |

`tb_serial_loopback_full` pushes every one of the 592 error patterns end to end through the serial
line, then adds framing errors, chained frames, resets in the start, data and stop bits, and 200 random
frames. A cycle-level monitor runs on every frame. It checks that events last exactly one cycle, that
the line changes only on tick edges, that RX busy covers exactly 9 bit periods, that the decoder status
is one-hot, and that `command_valid = word_valid & data_valid`. Across the four bit rates that is about
2.9 million assertions. To check that the test can actually fail, we planted three bugs in copies of the
design (a wrong syndrome bit, RX busy held one cycle too long, the transmitter not latching its data)
and the test caught each one.

<p align="center"><img src="docs/long_press_waveform.png" alt="long press waveform"><br/>
<sub>Two bounces on btnC, then a long press: exactly one frame is sent (<code>tx_count</code> 0 → 1).</sub></p>

### Run it

```bash
sudo apt install iverilog        # or: brew install icarus-verilog
./scripts/run_tests.sh
```

CI runs the same script on every push.

## FPGA results

Vivado 2022.1, part `xc7a35tcpg236-1`, post-synthesis utilization:

| design | LUTs | flip-flops | BRAM | DSP |
|---|---|---|---|---|
| `lab6d_top` (full link) | 122 (0.59%) | 124 (0.30%) | 0 | 0 |
| `protected_transmitter` | 31 | 14 | 0 | 0 |
| SECDED board (`wrapper`) | 36 | 20 | 0 | 0 |
| Hamming board (`basys3_wrapper`) | 39 | 36 | 0 | 0 |

All 124 flip-flops in `lab6d_top` are FDRE cells with synchronous reset, and no latches are inferred.
They break down as 2 reset synchronizer, 24 button conditioner, 24 bit-tick counter, 14 transmitter,
22 receiver, 25 animation-tick counter, 10 LED controller and 3 status.

<p align="center"><img src="docs/lab6d_top_rtl.png" alt="lab6d_top RTL schematic"></p>

To build for the board, create a Vivado RTL project for `xc7a35tcpg236-1` and add everything in
`rtl/` plus one `boards/<demo>/` folder (its `.v` and `.xdc`). Set that folder's module as top, then
synthesize, implement and generate the bitstream.

## Licence

MIT. See [LICENSE](LICENSE).
