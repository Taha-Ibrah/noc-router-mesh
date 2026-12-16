# 4×4 Network-on-Chip

A SystemVerilog Network-on-Chip connecting **16 routers in a 4×4 mesh**, with cocotb verification and an RTL-to-GDS ASIC implementation using **SKY130A high-density standard cells**.

## Architecture

- **Flit-by-flit switching:** Each 64-bit flit is independently addressed, routed, and arbitrated. Head/body/tail tags are carried as metadata for endpoints.
- **Deterministic XY routing:** Travel along X first, then Y, then deliver through the local port.
- **Five ports per router:** North, east, south, west, and local.
- **Input buffering:** One four-entry FIFO per input port.
- **Switching:** Five round-robin arbiters select traffic for a 5×5 crossbar.
- **Flow control:** Ready/valid handshakes provide backpressure when a receiver cannot accept data.

Router datapath:

```text
Input → FIFO → XY route computation → Switch allocator → 5×5 crossbar → Output
```

Each flit contains **50 payload bits**, an 8-bit packet ID, 4 destination-coordinate bits, and a 2-bit flit type. Local ports expose interfaces for external endpoints; processing elements are outside this design.

See [architecture.md](docs/architecture.md) for the full module hierarchy and flit layout.

## ASIC implementation and OpenROAD

The ASIC flow uses synthesis-compatible flattened RTL in `rtl_gds/flattened_rtl/`.

| Tool | Role in this project |
|---|---|
| Yosys | Logic synthesis and mapping to SKY130 standard cells |
| OpenSTA | Setup/hold, slew, and capacitance checks using timing constraints and parasitics |
| OpenROAD | Floorplanning, pin placement, tap cells, power-grid generation, placement, clock-tree synthesis, routing, electrical/antenna repair, and finishing |
| KLayout | GDS export/inspection, geometry DRC, and layout-versus-schematic verification |

OpenROAD scripts are in `rtl_gds/openroad/`. The finished checkpoint exports ODB, DEF, Verilog, SDC, and SPEF files under `rtl_gds/build/openroad/`; KLayout produces the final GDS. LVS compares that GDS with a reference generated from the finished ODB, including antenna diodes and decaps.

## Recorded ASIC results

| Metric | Result |
|---|---|
| Clock target | 20 ns / 50 MHz |
| OpenROAD reported cell area | 970,234 µm² (approximately 0.970 mm²) |
| Reported utilization | 46% |
| Worst setup slack | +9.16 ns |
| Worst hold slack | +0.10 ns |
| Slew / capacitance violations | 0 / 0 |
| Antenna-violating nets | 0 |
| Enabled geometry DRC | Passed — 0 markers |
| LVS | Passed — 194 compared circuits matched |

Timing results use **TT, 25°C, 1.8 V** and extracted routed-wire RC. The clock value is a design target, not a measured Fmax; cell area is distinct from die area. Evidence is in `rtl_gds/reports/finishing.log` and `rtl_gds/reports/drc_lvs/`.

## Verification and running

The mesh testbench covers reset/local delivery, multi-hop XY routing, parallel transfers, destination backpressure, and traffic/performance analysis. With Verilator and cocotb installed, run from the repository root:

```bash
make -C tb
```

The synthesis-compatible RTL has a separate testbench:

```bash
make -C rtl_gds/flattened_tb
```

The finished NoC layout is committed as `rtl_gds/build/openroad/noc_mesh_finished.gds.gz`. Open it directly in KLayout on macOS:

```bash
open -a /Applications/klayout.app rtl_gds/build/openroad/noc_mesh_finished.gds.gz
```

KLayout can open the compressed layout directly. If the uncompressed GDS is missing, restore it for the LVS runner with:

```bash
gzip -dk rtl_gds/build/openroad/noc_mesh_finished.gds.gz
```

Once the finished ODB and uncompressed GDS are available, rerun LVS with:

```bash
cd rtl_gds
bash lvs/run_lvs.sh
```

The LVS runner rebuilds the reference and reuses physical extraction when its input/rule signature matches. Add `--fresh` to force re-extraction. ASIC scripts currently contain local tool/PDK paths; adjust them for another installation. The uncompressed final GDS, ODB, and SPEF are kept locally. Some earlier physical checkpoints remain tracked.

## Scope and documentation

The RTL-to-GDS demonstration is complete for the chosen scope. Density verification was skipped; multi-corner and floating-metal-fill timing remain unverified. See the tape-out-readiness section in the flow guide for the remaining manufacturing/integration work.

- [Architecture](docs/architecture.md)
- [ASIC flow, verification results, and tape-out scope](docs/asic_flow_preview.md)
- [ASIC file types](docs/asic_files.md)
- [Tcl notes](docs/tcl_notes.md)
