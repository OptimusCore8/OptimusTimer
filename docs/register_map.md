# OptimusTimer (`TIMER0`) — Register Map & Programming Guide

## 1. Memory Map Overview

`OptimusTimer` exposes a synchronous 8-bit CPU bus interface (`addr[2:0]`, `wdata[7:0]`, `rdata[7:0]`, `we`). All registers reset to `8'h00` on active-high `rst`.

| Offset | Register Name | Access | Reset Value | Description |
| :--- | :--- | :--- | :--- | :--- |
| `3'h0` | **`TIMCTRL00`** | R/W | `8'h00` | Timer Control Register 0 (Compare Output Mode & `WGM[2:0]`) |
| `3'h1` | **`TIMCTRL01`** | R/W* | `8'h00` | Timer Control Register 1 (`FOC0x`, Capture Enables & `CS0[3:0]`) |
| `3'h2` | **`TIMFLAG0`** | R/W1C | `8'h00` | Timer Interrupt & Capture Status Flags (Write 1 to Clear) |
| `3'h3` | **`TIMCNT0`** | R/W | `8'h00` | 8-Bit Timer/Counter Value |
| `3'h4` | **`OCR0A`** | R/W** | `8'h00` | Output Compare Register A / Rising Edge Capture (`WGM = 3'h6`) |
| `3'h5` | **`OCR0B`** | R/W** | `8'h00` | Output Compare Register B / Falling Edge Capture (`WGM = 3'h6`) |
| `3'h6` | **`TIMCAP0`** | R/W** | `8'h00` | Dual 4-Bit Capture Overflow Counter (`WGM = 3'h6`) / Scratchpad |
| `3'h7` | *(Reserved)* | — | — | Reserved for future expansion (e.g., `TIMSK0` interrupt mask) |

*\*Bits `[7:6]` (`FOC0A`, `FOC0B`) are write-only strobes that always read back as `0`.*  
*\*\*Read-only when `WGM == 3'h6` (hardware capture mode); read/write in all other modes.*

---

## 2. Bit-Level Register Definitions

### `TIMCTRL00` (`3'h0`) — Timer Control Register 0

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Field** | `COM0A1` | `COM0A0` | `COM0B1` | `COM0B0` | `RES` | `WGM2` | `WGM1` | `WGM0` |
| **Access** | R/W | R/W | R/W | R/W | R/W | R/W | R/W | R/W |

* **`COM0A[1:0]` (Bits `[7:6]`):** Compare Output Mode for Channel A (`oc0a`).
* **`COM0B[1:0]` (Bits `[5:4]`):** Compare Output Mode for Channel B (`oc0b`).
* **`WGM[2:0]` (Bits `[2:0]`):** Waveform Generation Mode select.

#### Waveform Generation Modes (`WGM[2:0]`)

| `WGM[2:0]` | Mode Name | `TOP` | `TOV0` Set On | Description |
| :--- | :--- | :--- | :--- | :--- |
| `3'b000` (`3'h0`) | **Normal** | `0xFF` | `MAX` (`0xFF`) | Free-running 8-bit up-counter |
| `3'b001` (`3'h1`) | **Phase Correct PWM** | `0xFF` | `BOTTOM` (`0x00`) | Dual-slope symmetric PWM (fixed 8-bit `TOP`) |
| `3'b010` (`3'h2`) | **CTC** | `OCR0A` | `MAX` (`0xFF`) | Clear Timer on Compare Match A (programmable frequency) |
| `3'b011` (`3'h3`) | **Fast PWM** | `0xFF` | `MAX` (`0xFF`) | Single-slope high-frequency PWM (fixed 8-bit `TOP`) |
| `3'b100` (`3'h4`) | *Reserved* | — | — | Counter held idle |
| `3'b101` (`3'h5`) | **Phase Correct PWM** | `OCR0A` | `BOTTOM` (`0x00`) | Dual-slope symmetric PWM (programmable `TOP = OCR0A`) |
| `3'b110` (`3'h6`) | **Dual-Edge Capture** | `0xFF` | `MAX` (`0xFF`) | **Custom 12-bit rising/falling pulse capture on `incap`** |
| `3'b111` (`3'h7`) | **Fast PWM** | `OCR0A` | `TOP` (`OCR0A`) | Single-slope PWM (programmable `TOP = OCR0A`) |

---

### `TIMCTRL01` (`3'h1`) — Timer Control Register 1

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Field** | `FOC0A` | `FOC0B` | `TCFEE` | `TCREE` | `CS03` | `CS02` | `CS01` | `CS00` |
| **Access** | W | W | R/W | R/W | R/W | R/W | R/W | R/W |

* **`FOC0A` (Bit 7):** Force Output Compare A. Writing `1` in non-PWM modes (`WGM = 3'h0` or `3'h2`) immediately applies `COM0A[1:0]` to `oc0a` without setting `OCF0A`.
* **`FOC0B` (Bit 6):** Force Output Compare B. Writing `1` in non-PWM modes (`WGM = 3'h0` or `3'h2`) immediately applies `COM0B[1:0]` to `oc0b` without setting `OCF0B`.
* **`TCFEE` (Bit 5):** Timer Capture Falling Edge Enable (`1` = arm falling-edge capture in `WGM = 3'h6`).
* **`TCREE` (Bit 4):** Timer Capture Rising Edge Enable (`1` = arm rising-edge capture in `WGM = 3'h6`).
* **`CS0[3:0]` (Bits `[3:0]`):** 4-Bit Clock Select / Prescaler Divider.

#### Prescaler Encoding (`CS0[3:0]`)

| `CS0[3:0]` | Clock Source / Division |
| :--- | :--- |
| `4'h0` | Timer Stopped (`prescaler = 0`) |
| `4'h1` | `clk / 1` (No prescaling) |
| `4'h2` | `clk / 4` |
| `4'h3` | `clk / 8` |
| `4'h4` | `clk / 16` |
| `4'h5` | `clk / 32` |
| `4'h6` | `clk / 64` |
| `4'h7` | `clk / 128` |
| `4'h8` | `clk / 256` |
| `4'h9` | `clk / 512` |
| `4'ha` | `clk / 1024` |
| `4'hb`–`4'hf` | *Reserved (Stopped)* |

---

### `TIMFLAG0` (`3'h2`) — Timer Flag Register (`W1C`)

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Field** | `TCRE` | `TCFE` | `RES` | `RES` | `RES` | `OCF0B` | `OCF0A` | `TOV0` |
| **Access** | R/W1C | R/W1C | R | R | R | R/W1C | R/W1C | R/W1C |

* **`TCRE` (Bit 7):** Timer Capture Rising Edge Flag. Set when a rising edge is latched into `OCR0A` and `TIMCAP0[3:0]`. **Locks rising-edge capture until cleared by writing `1`.**
* **`TCFE` (Bit 6):** Timer Capture Falling Edge Flag. Set when a falling edge is latched into `OCR0B` and `TIMCAP0[7:4]`. **Locks falling-edge capture until cleared by writing `1`.**
* **`OCF0B` (Bit 2):** Output Compare Match B Flag (`TIMCNT0 == OCR0B`).
* **`OCF0A` (Bit 1):** Output Compare Match A Flag (`TIMCNT0 == OCR0A`).
* **`TOV0` (Bit 0):** Timer/Counter0 Overflow Flag.

---

### `TIMCAP0` (`3'h6`) — Capture Overflow Extension Register

| Bit | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Field** | `FALL_OVF[3:0]` | `FALL_OVF[3:0]` | `FALL_OVF[3:0]` | `FALL_OVF[3:0]` | `RISE_OVF[3:0]` | `RISE_OVF[3:0]` | `RISE_OVF[3:0]` | `RISE_OVF[3:0]` |
| **Access** | R (in `3'h6`) | R (in `3'h6`) | R (in `3'h6`) | R (in `3'h6`) | R (in `3'h6`) | R (in `3'h6`) | R (in `3'h6`) | R (in `3'h6`) |

* **`FALL_OVF[3:0]` (Bits `[7:4]`):** Counts 8-bit timer overflows while `TCFE == 0`; freezes automatically at the exact falling-edge capture event.
* **`RISE_OVF[3:0]` (Bits `[3:0]`):** Counts 8-bit timer overflows while `TCRE == 0`; freezes automatically at the exact rising-edge capture event.

---

## 3. Programming Guide: Custom 12-Bit Dual-Edge Capture (`WGM = 3'h6`)

In `WGM = 3'h6`, `OptimusTimer` expands 8-bit capture resolution to **12 bits (`4,096` timer ticks)** across both pulse edges without requiring CPU overflow-interrupt service routines:

1. **Initialize Registers:**
   * Ensure `WGM != 3'h6`, write `8'h00` to `TIMCAP0` and `TIMCNT0`, and clear stale flags (`TIMFLAG0 = 8'hFF`).
2. **Arm Capture & Start Timer:**
   * Write `8'h06` to `TIMCTRL00` (`WGM = 3'h6`).
   * Write `8'h31` to `TIMCTRL01` (`TCFEE = 1`, `TCREE = 1`, `CS0 = 4'h1` for `/1` prescaler).
3. **Poll for Completion:**
   * Wait until both `TCRE` (bit 7) and `TCFE` (bit 6) in `TIMFLAG0` read `1` (`(TIMFLAG0 & 8'hC0) == 8'hC0`). Because both flags lock upon capture, subsequent edges cannot overwrite the registers while the CPU reads them.
4. **Reconstruct 12-Bit Timestamps & Pulse Width:**
   ```c
   uint16_t t_rise = ((uint16_t)(TIMCAP0 & 0x0F) << 8) | OCR0A;
   uint16_t t_fall = ((uint16_t)(TIMCAP0 >> 4)   << 8) | OCR0B;

   // Modulo-4096 subtraction handles 12-bit wrap-around automatically
   uint16_t pulse_width_ticks = (t_fall - t_rise) & 0x0FFF;
   ```
5. **Re-Arm for Next Measurement:**
   * Clear `TCRE` and `TCFE` by writing `8'hC0` to `TIMFLAG0`.
