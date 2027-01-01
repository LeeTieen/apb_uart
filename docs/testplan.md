# Verification Plan — EF_UART_APB (AMBA APB3 UART)

## 1. DUT Overview
- **IP:** `EF_UART_APB` (Efabless open-source silicon-proven UART IP, Apache-2.0)
- **Parameters (default):** `SC = 8` (samples/bit), `MDW = 9` (max data width), `FAW = 4` (16-entry TX/RX FIFOs), `GFLEN = 8`
- **Interfaces:**
  - **AMBA APB3 Slave:** `PCLK`, `PRESETn`, `PSEL`, `PENABLE`, `PWRITE`, `PADDR[31:0]`, `PWDATA[31:0]`, `PRDATA[31:0]`, `PREADY` (0 wait-state, no `PSLVERR`)
  - **UART Serial:** `tx` (output), `rx` (input)
  - **Interrupt:** `IRQ` (active-high, `IRQ = |MIS`)
- **Baudrate Formula:** `Bit Period = (PR + 1) * SC` cycles of `PCLK`

## 2. Register Map Verification Matrix (17 Registers)

| Offset | Register | Bits | Reset | RTL Access | RAL Policy |
| :--- | :--- | :---: | :---: | :---: | :--- |
| `0x0000` | `RXDATA` | `[8:0]` | `0x000` | RO (pop FIFO) | Exclude from `bit_bash` (side-effect) |
| `0x0004` | `TXDATA` | `[8:0]` | `0x000` | WO (push FIFO) | Exclude from `bit_bash` / `hw_reset` |
| `0x0008` | `PR` | `[15:0]` | `0x0000` | RW | `hw_reset` + `bit_bash` |
| `0x000C` | `CTRL` | `[4:0]` | `0x00` | RW | `hw_reset` + `bit_bash` |
| `0x0010` | `CFG` | `[13:0]` | `0x3F08` | RW | `hw_reset` + `bit_bash` |
| `0x001C` | `MATCH` | `[8:0]` | `0x000` | RW | `hw_reset` + `bit_bash` |
| `0xFE00` | `RX_FIFO_LEVEL` | `[3:0]` | `0x0` | RO | `hw_reset` only |
| `0xFE04` | `RX_FIFO_THRESHOLD` | `[3:0]` | `0x0` | RW | `hw_reset` + `bit_bash` |
| `0xFE08` | `RX_FIFO_FLUSH` | `[0]` | `0x0` | RW (self-clear) | Exclude from `bit_bash` |
| `0xFE10` | `TX_FIFO_LEVEL` | `[3:0]` | `0x0` | RO | `hw_reset` only |
| `0xFE14` | `TX_FIFO_THRESHOLD` | `[3:0]` | `0x0` | RW | `hw_reset` + `bit_bash` |
| `0xFE18` | `TX_FIFO_FLUSH` | `[0]` | `0x0` | RW (self-clear) | Exclude from `bit_bash` |
| `0xFF00` | `IM` | `[9:0]` | `0x000` | RW | `hw_reset` + `bit_bash` |
| `0xFF04` | `MIS` | `[9:0]` | `0x000` | RO (`RIS & IM`) | `hw_reset` only |
| `0xFF08` | `RIS` | `[9:0]` | `0x000`* | RO (volatile) | Exclude from `bit_bash` (`TXE=1` after reset) |
| `0xFF0C` | `IC` | `[9:0]` | `0x000` | WO (W1C pulse) | Exclude from `bit_bash` / `hw_reset` |
| `0xFF10` | `GCLK` | `[0]` | `0x0` | RW | `hw_reset` + `bit_bash` |

*\*Note: `RIS[0]` (`TXE`) asserts 1 cycle after reset release because TX FIFO is empty.*

## 3. Testcase Plan

### Directed Tests (11)
| Test | Feature Verified | Pass Criteria |
| :--- | :--- | :--- |
| `tc_reg_reset` | RAL `uvm_reg_hw_reset_seq` + unmapped/WO reads | All reset values match (`CFG=0x3F08`); unmapped reads return `32'hDEADBEEF` |
| `tc_reg_rw` | RAL `uvm_reg_bit_bash_seq` + RO write protection | All RW bits toggle cleanly; APB writes to `RIS`/`MIS`/`LEVEL` have no effect |
| `tc_tx_basic` | 8N1 TX transmit via `TXDATA` | Serial monitor captures exact frames; `RIS.TXE` asserts when empty |
| `tc_rx_basic` | 8N1 RX receive via `rx` pin | `RXDATA` APB reads match driven frames |
| `tc_frame_formats` | `wlen` (5–9), `stp2` (1–2), `parity` (None/Odd/Even/Stick0/Stick1) | TX and RX pass across every format combination |
| `tc_baudrate` | Programmable `PR` (`0, 1, 4, 15`) | Bit timing matches `(PR + 1) * 8` PCLK cycles |
| `tc_loopback` | Internal loopback (`CTRL.lpen = 1`) | Data written to `TXDATA` appears intact in `RXDATA` |
| `tc_fifo_ctrl` | 16-deep TX/RX FIFO, thresholds (`TXB`/`RXA`), `FLUSH` | Level wraps to `0` at 16 (`RXF=1`), thresholds trigger `TXB`/`RXA`, flush resets level to `0` |
| `tc_error_flags` | `PRE`, `FE`, `OR`, `BRK` + `IM`/`MIS`/`IRQ`/`IC` | Each error sets `RIS` bit, propagates to `MIS`/`IRQ` when unmasked, clears via `IC` |
| `tc_match_timeout` | `MATCH` register + Receiver Timeout (`RTO`) | Matching frame sets `RIS.MATCH`; idle > `CFG.timeout` bits sets `RIS.RTO` |
| `tc_reset_mid_op` | `PRESETn` asserted during active TX/RX | DUT recovers cleanly; registers reset; subsequent traffic passes |

### Constrained-Random Tests (3 x Multi-Seed)
| Test | Scenario |
| :--- | :--- |
| `tc_tx_rx_random` | Full-duplex random data, `wlen`, `parity`, `stp2`, and `PR` |
| `tc_irq_random` | Randomized `IM` masks, error injections, thresholds, and `IC` clears checking `MIS == (RIS & IM)` and `IRQ == \|MIS` |
| `tc_stress_random` | Back-to-back APB accesses + burst TX/RX + FIFO flush + loopback |

## 4. Assertions & Functional Coverage
- **APB3 SVA (`tb_apb_sva.sv`):** `PENABLE` requires `PSEL`; `PENABLE` deasserts after `PSEL & PENABLE & PREADY`; `PADDR`/`PWRITE`/`PWDATA` remain stable from SETUP through ACCESS; no X/Z on control signals out of reset.
- **Functional Coverage (`tb_apb_uart_cov.sv`):** APB read/write/unmapped bins; `wlen` (5..9), `parity` (5 modes), `stp2` (1, 2), cross(`wlen`, `parity`, `stp2`); `PR` ranges; `CTRL` modes (`lpen`, `gfen`); FIFO empty/mid/full; all 10 `RIS` & `MIS` interrupt bits.

## 5. Spec-vs-RTL Audit Notes
1. **`GCLK`:** Default `ef_util_gating_cell` bypasses gating (`clk_o = clk`) unless compiled with `+define+CLKG_GENERIC` or `+define+CLKG_SKY130_HD`.
2. **`RIS`/`MIS` Access:** Read-Only in RTL (upstream README table erroneously lists `w`).
3. **Unmapped / WO Reads:** `PRDATA` returns `32'hDEADBEEF`; `PREADY` is tied `1'b1` (0 wait-state).
4. **4-bit `FIFO_LEVEL`:** Wraps from `15` to `0` when FIFO is full (16 entries); combine with `TXE`/`RXF` to distinguish empty vs full.
