# ePWM — An FPGA-Based PWM Generator for Resonant Converter Applications

The goal of this project was to build a **PWM generator for resonant power-converter applications** — the precise dead-time control, symmetric center-aligned switching, and fast fault protection that topologies like LLC or phase-shifted full-bridge converters need from their modulator. Texas Instruments' **C2000 ePWM** peripheral was chosen as the reference architecture for that modulator: it's the industry-standard six-plus-submodule signal path used across TI's power-electronics and motor-control product line, so this project reimplements it as synthesizable Verilog on a **Digilent Basys 3 (Xilinx Artix-7 XC7A35T)** board, driven from a soft-core processor over AXI4-Lite — instead of a fixed hardware peripheral, the PWM engine itself becomes reconfigurable logic that can be adapted to a specific converter's requirements.

> Developed during a research internship at **CSIR-CEERI, Chennai**, under the guidance of Dr. L. Padmavathi.

---

## Table of Contents

- [Why an FPGA PWM Generator for Resonant Converters?](#why-an-fpga-pwm-generator-for-resonant-converters)
- [Block Diagram](#block-diagram)
- [Architecture](#architecture)
- [Submodule Reference](#submodule-reference)
- [Signal Flow / Pipeline](#signal-flow--pipeline)
- [Repository Structure](#repository-structure)
- [FPGA vs. C2000: Design Comparison](#fpga-vs-c2000-design-comparison)
- [Verification](#verification)
- [Getting Started](#getting-started)
- [Current Status & Limitations](#current-status--limitations)
- [Roadmap](#roadmap)
- [Acknowledgments](#acknowledgments)

---

## Why an FPGA PWM Generator for Resonant Converters?

Resonant converters (LLC, phase-shifted full-bridge, and similar soft-switching topologies) put specific demands on their PWM stage: tight, independently-tunable dead-time between complementary switches to preserve zero-voltage switching, symmetric up-down (center-aligned) counting so both half-bridge legs stay in phase, and fast trip/fault protection since shoot-through in a resonant tank can destroy switches quickly. TI's ePWM architecture packages exactly those capabilities into dedicated submodules — Dead-Band for edge delay, Time-Base's up-down mode for center alignment, Trip-Zone for one-shot/cycle-by-cycle fault response — which is why it was chosen as the reference design for this project's modulator, rather than building a bespoke PWM scheme from scratch.

Reimplementing that architecture in Verilog, rather than using a C2000's fixed hardware peripheral, means the modulator itself is reconfigurable logic sitting next to a soft-core processor on the same fabric: submodules can be added, removed, re-pipelined, or ganged together to match a specific converter's requirements in ways a fixed ASIC peripheral can't be.

**Scope note:** this repository implements the general-purpose ePWM signal path (the six submodules below) as the modulator building block — it does not yet include resonant-converter-specific control (e.g. variable-frequency/burst-mode control for LLC, or closed-loop ZVS tracking). See [Roadmap](#roadmap).

## Block Diagram

![ePWM block diagram](bd.jpeg)

*(`bd.jpeg`, included in this repository, shows the six submodules and the signal/event paths between them — see the [AXI4-Lite Register Map](#axi4-lite-register-map) below for how they're wired up as a single peripheral.)*

## Architecture

The design mirrors TI's own submodule decomposition of ePWM. Each submodule below is an independently synthesizable, independently testable Verilog block with a narrow, event-driven interface to its neighbors — matching how the TI reference architecture itself is documented and taught.

```
                         ┌────────────────────────────────────────────────────────┐
                         │            AXI4-Lite slave (AXI_PWM_top.v)              │
                         │   8 × 32-bit registers, driven from an embedded         │
                         │   processor via Vitis (driver_vitis/main.c)             │
                         └───────────────┬──────────────────────────┬─────────────┘
                                          │                          │
                 SYNCI ──────►  ┌───────────────────┐               │
                                │     TIME-BASE      │  TBCTR, CTR_dir,
                                │  (up/down counter) │  CTR_zero, CTR_prd
                                └─────────┬───────────┘               │
                                          │                          │
                          TBCTR, CTR_dir, CTR_zero, CTR_prd          │
                                          ▼                          ▼
                                ┌───────────────────┐       ┌───────────────────┐
                                │  COUNTER-COMPARE   │       │   EVENT-TRIGGER    │
                                │ (CMPA/B, shadow     │──────►│ (INT / SOCA / SOCB │
                                │  load timing)       │ match │  prescaling)       │
                                └─────────┬───────────┘ evts  └────────┬──────────┘
                                          │                             │
                              CMPA/B match (up/down)          EPWMxINT / SOCA / SOCB
                                          ▼                     (to processor/ADC)
                                ┌───────────────────┐
                                │ ACTION QUALIFIER   │
                                │ (event → S/C/T/-   │
                                │  priority encoder)  │
                                └─────────┬───────────┘
                                          │ EPWMxA, EPWMxB
                                          ▼
                                ┌───────────────────┐
                                │     DEAD-BAND       │
                                │ (RED/FED delay,     │
                                │  polarity, bypass)  │
                                └─────────┬───────────┘
                                          │ EPWMxA_out, EPWMxB_out
                                          ▼
                                ┌───────────────────┐
                                │     TRIP-ZONE        │
                                │ (OSHT/CBC latch,     │
                                │  force Hi/Lo/Hi-Z)   │
                                └─────────┬───────────┘
                                          │
                                          ▼
                              EPWMxA_out / EPWMxB_out
                                  (Basys 3 GPIO pins)
```

## Submodule Reference

All six modules use `clk` + active-low `rst_n`. Widths below match the RTL exactly.

### 1. Time-Base — `top_module/SUBmodules/time_base_submodule.v` (`module time_base_submodule`)
The master counter for the channel. Generates `TBCTR`, the zero/period pulses every other submodule keys off of, and supports up / down / up-down / freeze counting with shadow-loaded period and phase-sync.

| Direction | Signal | Width | Description |
|---|---|---|---|
| in | `TBPRD` | 16 | Period register |
| in | `CTRMODE` | 2 | `00` Up · `01` Down · `10` Up-Down · `11` Freeze |
| in | `TBPHS` | 16 | Phase offset, loaded on `SYNCI` |
| in | `SYNCI` | 1 | Hardware sync pulse (chains multiple channels) |
| out | `TBCTR` | 16 | Live counter value |
| out | `CTR_dir` | 1 | 1 = counting up |
| out | `CTR_zero` | 1 | Pulse when `TBCTR == 0` |
| out | `CTR_prd` | 1 | Pulse when `TBCTR == TBPRD` |
| out | `SYNCO` | 1 | Pass-through sync for cascading channels |

Used in this project's **up-down (center-aligned) mode** — nominal design point is 100 kHz (`TBPRD = 500`).

### 2. Counter-Compare — `top_module/SUBmodules/counter_comparator_submodule.v` (`module counter_compare_submodule`)
Compares `TBCTR` against two shadow-loaded compare registers and produces direction-qualified match pulses.

| Direction | Signal | Width | Description |
|---|---|---|---|
| in | `TBCTR`, `CTR_dir`, `CTR_zero`, `CTR_prd` | — | From Time-Base |
| in | `CMPA_shadow`, `CMPB_shadow` | 16 each | Compare values (shadow registers) |
| in | `SHADOW_MODE` | 2 | `00` load on zero · `01` load on period · `10` load on either |
| out | `CMPA_match_up/down`, `CMPB_match_up/down` | 1 each | Direction-qualified match pulses |

### 3. Action Qualifier — `top_module/SUBmodules/Action_Qual_submodule.v` (`module action_qualifier_submodule`)
Priority-encodes the six possible events (`CMPB↓ > CMPB↑ > CMPA↓ > CMPA↑ > CTR_prd > CTR_zero`) into a Set/Clear/Toggle/Nothing action on each output pin, per TI's `AQCTLA`/`AQCTLB` encoding.

| Direction | Signal | Width | Description |
|---|---|---|---|
| in | `CTR_zero`, `CTR_prd`, `CMPA_match_*`, `CMPB_match_*` | 1 each | Event inputs |
| in | `AQCTLA`, `AQCTLB` | 12 each | Per-event action select (`00` nothing · `01` clear · `10` set · `11` toggle) |
| out | `EPWMxA`, `EPWMxB` | 1 each | Raw (pre-dead-band) PWM outputs |

### 4. Dead-Band — `top_module/SUBmodules/deadband_submodule.v` (`module deadband`)
Inserts independently-configurable rising-edge and falling-edge delays to prevent shoot-through in half-bridge drives, with selectable input routing, output polarity, and per-path bypass.

| Direction | Signal | Width | Description |
|---|---|---|---|
| in | `EPWMxA_in`, `EPWMxB_in` | 1 each | From Action Qualifier |
| in | `DBRED`, `DBFED` | 10 each | Rising / falling edge delay, in clock cycles |
| in | `IN_MODE` | 2 | Selects which input feeds the RED/FED counters |
| in | `POL_sel` | 2 | Active-high / active-low polarity per output |
| in | `OUT_mode` | 2 | Per-path bypass (use delayed vs. ideal signal) |
| out | `EPWMxA_out`, `EPWMxB_out` | 1 each | Dead-band-adjusted PWM pair |

### 5. Trip-Zone — `top_module/SUBmodules/trip_zone_submodule.v` (`module trip_zone_submodule`)
Latches one-shot (`TZ_OSHT`, software-cleared) and cycle-by-cycle (`TZ_CBC`, auto-cleared at `CTR_zero`) fault inputs and forces the output pair to a safe state (Hi-Z / forced-high / forced-low) on trip.

| Direction | Signal | Width | Description |
|---|---|---|---|
| in | `EPWMxA_in`, `EPWMxB_in` | 1 each | From Dead-Band |
| in | `TZ_OSHT`, `TZ_CBC` | 1 each | Fault trigger inputs |
| in | `CLR_OSHT` | 1 | Software clear for the OSHT latch |
| in | `TZCTL_A`, `TZCTL_B` | 2 each | `00` Hi-Z · `01` force high · `10` force low · `11` no action |
| out | `EPWMxA_out`, `EPWMxB_out` | 1 each | Final PWM pair to GPIO |
| out | `EPWMxA_en`, `EPWMxB_en` | 1 each | Tri-state buffer enables (top-level use) |
| out | `TZ_INT` | 1 | Fault interrupt to processor |

### 6. Event-Trigger — `top_module/SUBmodules/Event_Trigger_submodule.v` (`module event_trigger_submodule`)
Independently mux-selects and prescales an interrupt path and two ADC start-of-conversion paths (`SOCA`/`SOCB`) from the same Time-Base/Counter-Compare event set.

| Direction | Signal | Width | Description |
|---|---|---|---|
| in | `CTR_zero`, `CTR_prd`, `CMPA_match_*`, `CMPB_match_*` | 1 each | Shared event set |
| in | `INTSEL`, `SOCASEL`, `SOCBSEL` | 3 each | Selects which event drives each path |
| in | `INTPRD`, `SOCAPRD`, `SOCBPRD` | 2 each | Prescale (`00` disable · `01`/`10`/`11` fire every 1st/2nd/3rd event) |
| out | `EPWMxINT`, `EPWMxSOCA`, `EPWMxSOCB` | 1 each | One-cycle pulses to processor / ADC |

## AXI4-Lite Register Map

`AXI_PWM_top.v` is a hand-written AXI4-Lite slave (not a Vivado-autogenerated wrapper) with eight 32-bit registers at word-aligned offsets `0x00`–`0x1C`, addressed via `S_AXI_AWADDR[4:2]` / `S_AXI_ARADDR[4:2]`. Each register packs the configuration fields for one submodule:

| Offset | Register | Bit fields |
|---|---|---|
| `0x00` | Time-Base | `[15:0]` TBPRD · `[17:16]` CTRMODE · `[31:18]` TBPHS (14 bits — the submodule's TBPHS port is 16 bits wide, so the top two bits are effectively tied low by this mapping) |
| `0x04` | Counter-Compare | `[15:0]` CMPA_shadow · `[31:16]` CMPB_shadow — `SHADOW_MODE` is hardwired to `00` (load on zero) at the top level, not software-configurable yet |
| `0x08` | Action Qualifier | `[11:0]` AQCTLA · `[23:12]` AQCTLB |
| `0x0C` | Dead-Band | `[9:0]` DBRED · `[19:10]` DBFED · `[21:20]` IN_MODE · `[23:22]` POL_sel · `[25:24]` OUT_mode |
| `0x10` | Trip-Zone | `[1:0]` TZCTL_A · `[3:2]` TZCTL_B · `[4]` CLR_OSHT (`TZ_OSHT`/`TZ_CBC` hardware fault inputs are tied low at the top level — see the wiring note under [Signal Flow](#signal-flow--pipeline)) |
| `0x14` | Event-Trigger | `[2:0]` INTSEL · `[4:3]` INTPRD · `[7:5]` SOCASEL · `[9:8]` SOCAPRD — `SOCBSEL`/`SOCBPRD` are hardwired to `0` (SOCB path unused) |
| `0x18` | Reserved | Unused |
| `0x1C` | Reserved | Unused |

`SYNCI` on Time-Base is tied to `1'b0` at the top level (single-channel design — no multi-channel sync chaining yet).

### Software driver (`driver_vitis/main.c`)

A Vitis application that configures the peripheral over the AXI4-Lite bus at base address `0x00010000` and then idles:

| Write | Value | Effect |
|---|---|---|
| `PWM_BASE + 0x00` | `0x00020014` | `TBPRD = 20`, up-down count mode |
| `PWM_BASE + 0x04` | `0x0000000A` | `CMPA = 10` (50% duty at `TBPRD = 20`) |
| `PWM_BASE + 0x08` | `0x000A0060` | `AQCTLA`/`AQCTLB` complementary set/clear actions on CMPA match |
| `PWM_BASE + 0x0C` | `0x03801405` | `DBRED = DBFED = 5` cycles, RED/FED enabled, channel B inverted |

This is the exact configuration (`TBPRD = 20`) used for the 2.5 MHz hardware-verified test point noted in [Current Status & Limitations](#current-status--limitations).

## Signal Flow / Pipeline

```
Time-Base → Counter-Compare → Action Qualifier → Dead-Band → Trip-Zone → GPIO
                    │
                    └──────────→ Event-Trigger → EPWMxINT / EPWMxSOCA / EPWMxSOCB
```

The output path (Time-Base → ... → Trip-Zone) is combinational-then-registered at each stage, giving a fixed pipeline latency from a Counter-Compare match to the GPIO pin. Event-Trigger taps off the same Time-Base/Counter-Compare events but runs in parallel — it does not sit in the output signal path.

**Current top-level wiring note:** in `AXI_PWM_top.v`, Trip-Zone's hardware fault inputs (`TZ_OSHT`, `TZ_CBC`) are tied to `1'b0` and its `EPWMxA_en`/`EPWMxB_en`/`TZ_INT` outputs are left unconnected — so Trip-Zone is in the signal path (its `TZCTL_A`/`TZCTL_B`/`CLR_OSHT` register bits work) but has no live external fault source yet. Event-Trigger is fully instantiated but its `EPWMxINT`/`EPWMxSOCA`/`EPWMxSOCB` outputs aren't brought out to top-level ports, so interrupt/SOC generation isn't observable outside the FPGA in the current build.

## Repository Structure

```
ePWM/
├── bd.jpeg                                        # Block diagram (embedded above)
├── constraints/
│   └── baysys3_top.xdc                            # Basys 3 pin/clock constraints
├── driver_vitis/
│   └── main.c                                      # Vitis firmware: configures the ePWM over AXI4-Lite
├── testbenches/
│   ├── tb_time_base_submodule.v                    # Testbench for Time-Base
│   ├── tb_counter_comparator_submodule.v           # Testbench for Counter-Compare
│   ├── tb_action_qual.v                            # Testbench for Action Qualifier
│   ├── tb_deadband.v                               # Testbench for Dead-Band
│   ├── tb_trip_zone_submodule.v                    # Testbench for Trip-Zone
│   └── tb_event_trigger.v                          # Testbench for Event-Trigger
└── top_module/
    ├── AXI_PWM_top.v                                # Top-level AXI4-Lite slave + submodule integration
    └── SUBmodules/
        ├── time_base_submodule.v                    # 1. Time-Base
        ├── counter_comparator_submodule.v           # 2. Counter-Compare
        ├── Action_Qual_submodule.v                  # 3. Action Qualifier
        ├── deadband_submodule.v                     # 4. Dead-Band
        ├── trip_zone_submodule.v                    # 5. Trip-Zone
        └── Event_Trigger_submodule.v                # 6. Event-Trigger
```

`AXI_PWM_top.v` instantiates all six submodules and exposes them as an AXI4-Lite slave (see [AXI4-Lite Register Map](#axi4-lite-register-map) below), so the design is no longer six standalone blocks — there's a real top level. Digital Compare and PWM Chopper are the two TI submodules not built here (see [FPGA vs. C2000](#fpga-vs-c2000-design-comparison)).

## FPGA vs. C2000: Design Comparison

TI's own reference architecture decomposes ePWM into **eight** submodules: Time-Base, Counter-Compare, Action Qualifier, Dead-Band, PWM Chopper, Event-Trigger, Trip-Zone, and Digital Compare. This repository implements six of those — Time-Base, Counter-Compare, Action Qualifier, Dead-Band, Trip-Zone, and Event-Trigger — the core signal-generation and protection path. PWM Chopper (for transformer-isolated gate drives) and Digital Compare (comparator-driven trip routing) are not yet implemented.

| Aspect | TI C2000 ePWM (hardware peripheral) | This FPGA implementation |
|---|---|---|
| Implementation | Fixed-function silicon block, one instance per PWM channel | Synthesizable Verilog on Artix-7 fabric, instantiated per channel |
| Submodules | 8 (adds PWM Chopper, Digital Compare) | 6 (Chopper and Digital Compare not yet built) |
| Counter width | Typically 16-bit `TBCTR` | 16-bit `TBCTR` — matches |
| TBCLK | Derived from SYSCLKOUT, commonly 60–200 MHz depending on device family | Verified at 2.5 MHz on Basys 3 hardware (100 kHz nominal design point) |
| High-resolution PWM | Optional HRPWM extension (sub-TBCLK edge placement via MEP scaling) | Not implemented — edge placement resolution is one TBCLK period |
| Register access | Memory-mapped peripheral registers on the C28x core's local bus | Hand-written AXI4-Lite slave (8 × 32-bit registers), configured from an embedded processor via Vitis firmware |
| Reconfigurability | Fixed at fabrication — submodule set and datapath can't change | Submodule composition, pipelining, and channel count are all design-time (and re-synthesis-time) choices |
| Verification method | Datasheet-characterized, factory-tested | Verilog testbenches per submodule + oscilloscope capture on hardware |

**Read this table as a trade-off, not a scorecard.** The C2000 peripheral wins on maximum switching frequency, edge-placement resolution (HRPWM), and out-of-the-box reliability — it's purpose-built silicon with a datasheet behind every number. What the FPGA version offers instead is transparency (every submodule's RTL is inspectable and modifiable) and reconfigurability (the datapath itself is not fixed at fabrication). This project has **not** been benchmarked against a C2000 part on the same metric — the comparison above is architectural, not a head-to-head performance claim.

## Verification

Every submodule has a dedicated, self-checking testbench under `testbenches/` exercising its Verilog counterpart in `top_module/SUBmodules/`:

| Submodule | Testbench |
|---|---|
| Time-Base | `testbenches/tb_time_base_submodule.v` |
| Counter-Compare | `testbenches/tb_counter_comparator_submodule.v` |
| Action Qualifier | `testbenches/tb_action_qual.v` |
| Dead-Band | `testbenches/tb_deadband.v` |
| Trip-Zone | `testbenches/tb_trip_zone_submodule.v` |
| Event-Trigger | `testbenches/tb_event_trigger.v` |

There is no dedicated testbench for `AXI_PWM_top.v` itself in this repo — the integrated design was verified on hardware instead (see below).

**Hardware verification:** the design has been verified on a Basys 3 board with an oscilloscope, hardware-tested up to 2.5 MHz TBCLK against the 100 kHz nominal design point. Hardware verification to date is oscilloscope-only — there is no motor or closed-loop test in this repository.

## Getting Started

### Simulation (any Verilog simulator, e.g. Vivado xsim / Icarus Verilog)

```bash
# Example with Icarus Verilog, Time-Base submodule
iverilog -o tb_time_base.vvp top_module/SUBmodules/time_base_submodule.v testbenches/tb_time_base_submodule.v
vvp tb_time_base.vvp
```

Repeat per submodule using the matching file under `testbenches/` — each testbench instantiates only its own DUT, so no top-level wiring is required to simulate an individual block.

### Synthesis (Vivado, Basys 3 / XC7A35T)

1. Create a new Vivado project targeting `xc7a35tcpg236-1` (Basys 3).
2. Add `top_module/AXI_PWM_top.v` and everything under `top_module/SUBmodules/` as design sources.
3. Instantiate `AXI_PWM_top` as an AXI4-Lite peripheral in a Vivado block design (alongside your embedded processor / AXI interconnect), or wire it directly if you're not using IP integrator.
4. Add `constraints/baysys3_top.xdc` as a constraints source — it maps `clk_in1_0` to the Basys 3's 100 MHz oscillator (pin `W5`), `reset_rtl_0` to the center pushbutton (pin `U18`), and `EPWMxA_0`/`EPWMxB_0` to PMOD JC pins 1 and 2 (`K17`/`M18`). Adjust port names if your block-design wrapper names them differently.

### Software (Vitis)

Build `driver_vitis/main.c` as a Vitis application targeting your embedded processor and run it after programming the bitstream — it writes the Time-Base, Counter-Compare, Action Qualifier, and Dead-Band registers (base address `0x00010000`) to bring the PWM pair up, then idles. See the [register map](#axi4-lite-register-map) above for what each write does.

## Current Status & Limitations

- Six submodules implemented and individually testbenched: Time-Base, Counter-Compare, Action Qualifier, Dead-Band, Trip-Zone, Event-Trigger.
- Integrated behind a hand-written AXI4-Lite slave (`AXI_PWM_top.v`), with a Vitis driver (`driver_vitis/main.c`) and Basys 3 pin constraints (`constraints/baysys3_top.xdc`) checked into the repo.
- At the current top level, Trip-Zone's hardware fault inputs (`TZ_OSHT`/`TZ_CBC`) are tied low and Event-Trigger's `EPWMxINT`/`EPWMxSOCA`/`EPWMxSOCB` outputs aren't brought out to top-level ports — both submodules are instantiated and simulate correctly standalone, but aren't yet exercised end-to-end on hardware.
- `SHADOW_MODE` (Counter-Compare) and `SYNCI` (Time-Base) are hardwired rather than software-configurable; single-channel design only.
- PWM Chopper and Digital Compare submodules (present in TI's 8-submodule reference architecture) are not implemented.
- Hardware verification is oscilloscope-only; no motor drive or closed-loop control has been tested.
- Nominal design point is 100 kHz (`TBPRD = 500`); hardware-verified up to 2.5 MHz (`TBPRD = 20`) — matching the configuration in `driver_vitis/main.c`.

## Roadmap

- [ ] Wire Trip-Zone's `TZ_OSHT`/`TZ_CBC` to a real fault source (comparator or GPIO pin) instead of tying them low
- [ ] Bring Event-Trigger's `EPWMxINT`/`EPWMxSOCA`/`EPWMxSOCB` out to top-level ports (interrupt controller / ADC start-of-conversion)
- [ ] Make `SHADOW_MODE` and `SYNCI` software-configurable via the register map
- [ ] PWM Chopper submodule
- [ ] Digital Compare submodule
- [ ] Multi-channel synchronization via `SYNCI`/`SYNCO` chaining (multiple `AXI_PWM_top` instances)
- [ ] Resonant-converter-specific control on top of this modulator core (e.g. variable-frequency/burst-mode operation for LLC, closed-loop ZVS tracking)

## Acknowledgments

Developed as part of a Practice School-I (PS-1) internship at **CSIR-Central Electronics Engineering Research Institute (CEERI), Chennai**, under the supervision of **Dr. L. Padmavathi**.
