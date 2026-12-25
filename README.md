# OptimusTimer (`TIMER0`)

A custom, synthesizable 8-bit hardware timer, PWM generator, and dual-edge 12-bit input capture peripheral written in SystemVerilog for the **OptimusCore8** microcontroller SoC.

Inspired by the ATmega328P Timer/Counter0 architecture, **OptimusTimer** enhances the classic design with a finer 4-bit power-of-2 prescaler and a hardware **Dual-Edge 12-Bit Input Capture Mode (`WGM = 3'h6`)** capable of measuring full PWM pulse widths without CPU overflow-interrupt overhead.

---

## Key Features

* **8-Bit Memory-Mapped CPU Bus Interface:** Synchronous write (`we`, `addr[2:0]`, `wdata[7:0]`) and combinational zero-latency read (`rdata[7:0]`) across 7 registers (`3'h0`–`3'h6`, with `3'h7` reserved for future interrupt masking).
* **4-Bit 10-Step Prescaler (`CS0[3:0]`):** Free-running 10-bit binary prescaler generating single-cycle synchronous enable ticks (`clk/1`, `clk/4`, `clk/8`, `clk/16`, `clk/32`, `clk/64`, `clk/128`, `clk/256`, `clk/512`, and `clk/1024`).
* **Full Waveform Generation Modes (`WGM[2:0]`):**
  * `3'h0` — Normal Mode (`TOP = 0xFF`)
  * `3'h1` — Phase Correct PWM (`TOP = 0xFF`)
  * `3'h2` — Clear Timer on Compare Match (`CTC`, `TOP = OCR0A`)
  * `3'h3` — Fast PWM (`TOP = 0xFF`)
  * `3'h5` — Phase Correct PWM (`TOP = OCR0A`)
  * `3'h6` — **Custom Dual-Edge 12-Bit Input Capture Mode**
  * `3'h7` — Fast PWM (`TOP = OCR0A`)
* **Dual Compare Channels (`OC0A` & `OC0B`):** Independent output compare units supporting toggle, clear, and set behaviors alongside `FOC0A`/`FOC0B` force-output-compare strobes.
* **Custom 12-Bit Dual-Edge Input Capture (`WGM = 3'h6`):**
  * 2-flip-flop synchronizer + edge detector on `incap` for metastability protection.
  * Simultaneous rising-edge (`OCR0A` + `TIMCAP0[3:0]`) and falling-edge (`OCR0B` + `TIMCAP0[7:4]`) timestamping.
  * Hardware **lock-until-cleared** protection via `TCRE` and `TCFE` flags to prevent timestamp overwrites before CPU readout.
* **Write-1-to-Clear (`W1C`) Status Flags:** Atomic flag clearing in `TIMFLAG0` without read-modify-write hazards.

---

## Architecture Overview

![OptimusTimer Architecture Overview](docs/architecture.jpg)

---

## Repository Structure

![OptimusTimer Repository Structure](docs/repository.jpg)

---

## Simulation & Verification

Verified using **Icarus Verilog (`-g2012`)** and **Surfer** across 6 directed test scenarios (Normal overflow + W1C clearing, prescaler division accuracy, CTC square-wave toggle, Fast/Phase-Correct PWM duty cycles, and Dual-Edge 12-bit Input Capture with overflow tracking and lock verification).

### Run Simulation

```bash
# Compile RTL and testbench with SystemVerilog-2012 support
iverilog -g2012 -o sim.vvp rtl/optimus_timer0.sv tb/optimus_timer0_tb.sv

# Execute simulation and generate VCD dump
vvp sim.vvp

# Open waveforms in Surfer (or GTKWave)
surfer timer0.vcd
```

### Waveform Preview

![OptimusTimer Simulation Waveform](docs/waveform.jpg)

---

## Documentation

For complete register bit definitions, prescaler encodings, and firmware pulse-width calculation formulas, see [**`docs/register_map.md`**](docs/register_map.md).
