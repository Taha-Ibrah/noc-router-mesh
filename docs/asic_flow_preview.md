Architecture during ASIC (RTL-GDSII) Flow.

**Statistics can be viewed in .log files.**

**Common Terminology:**

_Process Design Kit (PDK)_ - Complete collection of files provided by semiconductor foundry.
    - Timing/Power (.lib): Gate delays, power arcs, pin directions for synthesis and STA
    - Behavior Models (.v): Verilog description of standard cells for functional simulation
    - Physical Abstractions (.lef): Boundary sizes and pin locations for Place & Route.
    - Full Layout (.gds/.oat): Exact transistor geometries and silicon mask layers.
    - ETC.

_Cells_ - pre-designed, pre-tested functional building blocks provided by foundry PDK. Designers snap these ready-made blocks together.

_Driver_ - This is the cell output that sends an electrical signal onto a wire.

__How are common ASIC violations caused?__

**Capacitance violations** happen when a driver has more electrical load than its allowed limit. The load comes from input pins of connected cells and the connecting wires.

**Slew violations** happen when a signal rises or falls more slowly than its allowed transition-time limit.

**Setup violations** happen when data arrives too late to meet the receiving register's setup deadline.

**Hold violations** happen when new data arrives too early, before the receiving register's hold requirement is satisfied.

**Fanout violations** happen when a driver's total fanout load exceeds its allowed limit. Fanout load may use weighted pin loads rather than a simple pin count.

**Antenna violations** happen when exposed metal or via area relative to connected transistor gate area exceeds the manufacturing antenna rules, accounting for protective diode diffusion. Charge collected during plasma etching can damage the gate oxide.

**Short violations** happen when conductive shapes unintentionally connect nets that should remain separate.

**Metal-spacing violations** happen when metal shapes are closer together than the applicable spacing rule allows.

**Via/cut-spacing violations** happen when contact or via cuts are closer together than their required minimum spacing.

**Minimum-geometry violations** happen when a wire is too narrow, a metal shape has too little area, or an enclosed hole is smaller than the applicable rule permits.

**Placement violations** happen when cells overlap, extend outside allowed placement regions, or do not occupy legal row sites and orientations.

**Unrouted/open connections** happen when a required connection has no continuous conductive path between its pins.

**Metal-density violations** happen when the metal coverage inside a specified checking window falls outside the permitted range.

**LVS mismatches** happen when the circuit extracted from the layout differs from the reference netlist in devices or connections. LVS means Layout Versus Schematic.

**IR-drop violations** happen when voltage lost through the power network exceeds the selected supply-drop budget.

**EXAMPLES**

These examples illustrate failing checks; they are not a list of current project violations. Limits depend on the applicable library, constraints, and process rules.

| Violation | Example |
|---|---|
| Capacitance | A driver sees **0.320 pF**, exceeding its **0.048 pF** limit |
| Slew | Its transition takes **9.195 ns**, exceeding its **1.487 ns** limit |
| Setup | Data arrives at **19.40 ns**, after its **19.00 ns** deadline: slack is **-0.40 ns** |
| Hold | New data arrives at **0.10 ns**, but must not arrive before **0.20 ns**: slack is **-0.10 ns** |
| Fanout | A driver sees **64 unit-weight loads**, exceeding a fanout limit of **32** |
| Antenna | A measured antenna ratio is **476.02**, exceeding its allowed ratio of **400.00** |
| Short | Metal belonging to **net A** touches metal belonging to **net B**, electrically connecting them |
| Metal spacing | Two met1 wires are **0.10 µm** apart where the applicable minimum spacing is **0.14 µm** |
| Via/cut spacing | Two via cuts are **0.10 µm** apart where the applicable minimum spacing is **0.17 µm** |
| Minimum wire width | A met1 wire is **0.10 µm** wide where the applicable minimum width is **0.14 µm** |
| Minimum metal area | A met1 shape has **0.050 µm²** area where the applicable minimum is **0.083 µm²** |
| Minimum hole area | A hole enclosed by met1 has **0.080 µm²** area where the applicable minimum is **0.140 µm²** |
| Placement | Two standard cells occupy **the same row sites**, causing an overlap |
| Unrouted/open | A driver output and its receiving input **have no continuous wire-and-via connection** |
| Metal density | A checking window has **20% metal coverage**, below an illustrative **30% minimum** |
| LVS | The reference netlist connects **A to B**, but the extracted layout connects **A to C** |
| IR drop | A **1.80 V** supply reaches a cell at **1.60 V**: the **0.20 V** drop exceeds an illustrative **0.10 V** budget |

References: [SKY130 antenna rules](https://skywater-pdk.readthedocs.io/en/main/rules/antenna.html), [OpenROAD electrical/timing repair](https://openroad.readthedocs.io/en/latest/main/src/rsz/README.html), [KLayout LVS](https://www.klayout.de/doc/manual/lvs_intro.html).

_Why is Capacitance so important in ASIC?_ - Capacitance matters because every signal transition requires movement of electrical charge. A driver must charge a connection to raise its voltage and discharge it to lower its voltage.












**1: UNMAPPED Yosys (GENERIC Gate-level synthesis)**
    - Open-source framework for RTL Logic Synthesis
    - Converts HDL to a gate-level netlist
    - In unmapped synthesis, hdl is evaluated independently from any technology. Evaluates through generic logic gates and represnts in generic logic representations.
***Issue:***
    - The original RTL used unpacked arrays of flit structs as module ports. Yosys frontend had limited support for SystemVerilog constructs.
    - Created a "Flattened" RTL version, consisting of one long row of bits.
    - This change addressed how the hardware was expressed - not the intended NoC behavior. "Flattening" means to simplify the data interface, rather than merging the entire module hierarchy.

**2: MAPPED SYNTHESIS (Using Yosys)**
    - To continue with mapped synthesis, 2 items are needed
        - Unmapped netlist
        - Target Technology Library (.lib file): Catalog of physical gates available in target ASIC process or FPGA family. In this case, using SKYWater Technology Open-Source 130-nm cells.
    - Produced technology-mapped netlist. Replaced generic logic with exact physical standard cells available in (.lib) file.

**3: OpenSTA (Static Timing Analysis)**
    - After synthesis, move onto static timing analysis.
    - Inputs required:
        - Complete timing constraint file (.sdc)
        - Gate-level Netlist (.v): Structural Verilog from synthesis
        - Target timing library from .lib: Gate delays and pin requirements from foundry PDK
    - Calculates whether every register-to-register path in MAPPED netlist meets speed requirements set by the timing constraints (.sdc file).
    Key components of the .sdc file:
        - _Input Delay:_
        - _Output Delay:_
        - _Hold Uncertainty:_
        - _Clock Transition:_
        - _Output Load:_
    - Checks for setup and hold violations.
        - Setup Violation: data arrives too late for clk edge
        - Hold Violation: data changes too quickly
    - Important Outputs:
        - __Worst Negative Slack (WNS):__ Single worst timing violation in the entire chip. (-)ve slack means that chip will not work reliably at target clock speeds (data arrived late).
        - __Total Negative Slack (TNS):__ Sum of all negative slacks. Tells how widespread timing problems are in the entire chip.
        - __Slew Violations:__ A signal transition time (how fast voltage rises/falls) that exceeds maximum allowed limit. The signal is changing too slowly, risking logic errors, noise, power loss.
        - __Capacitive Violations:__ Total load capacitance (pin capacitance of receiver gates plus wire routing capacitance) attached to an output in that exceeds driver's maximum allowed limit. This means driver cell is overloaded.

**4: Floorplanning (OpenROAD):** First step of PHYSICAL DESIGN. Define chip's core area, shape, place large macros (IP blocks), build power distribution network, and reserve space for I/O pins before standard cell placement.
    - Die & Core Sizing: Setting total chip dimension and usable area for standard cells.
    - Macro placement: Positioning fixed blocks so routing channels remain open and congestion is minimized.
    - Power Distribution Network: Design metal power railes, rings, and stripes to prevent voltage (IR drop)
    - Pin Assignment: Placing input/output signal pads or bump locations around chip periphery.

**5: Pin Placement:** Physical assignment of chip's input, output and clock ports along the die or core boundaries, aligning internal logic with package pins.
    - Minimize wirelength: Position I/O pins close to internal registers or IP blocks to reduce delay.
    - Reduce Edge Congestion: Spread out signal pins evenly around perimenter to prevent routing bottlenecks where all wires try to exit cores at once.
    - Power/Clock Allocation: Dedicate clean, noise-isolated regions for power pads and clock input pins to maintain **signal integrity.**

**6: Tap/Endcap Insertion:** Non-logic helper cells are injected into standard cell rows to prevent electrical failure (latch-up) and satisfy foundry manufacturing rules at row boundaries.
    - Tap Cell: Connect semiconductor substrate (p-type silicon) and n-well directly to ground and power
    - Endcap Cell: Cap the open physical edges of standard cell rows.

**7: PDN Generation:** This is the chip's internal electrical grid. Delivers stable power (V_DD) and ground (V_SS) from external pins to every single transistor, preventing voltage drops.
    - If the power grid is too thin or poorly designed, high currents flowing through resistive metal wires cause voltage drop known as IR Drop.

**8: Glocal Placement:** EDA tools determines the approximate locations for standard cells inside the core. Arranges the actual circuit and adjusts cell positioning to improve the arrangement. Tool estimates wire lengths and routing demand, since the goal is to establish a useful overall arrangement.

**9: Placement Optimization:** Improves the circuit after global placement has established approximate cell connections. Because OpenROAD has a better connection on how long the connections will be and how much electrical load each driver must handle, it uses that information to then:
    - Insert Buffers: Split a large load so one gate does not have to drive every receiver directly.
    - Resize cells: Replace weak gate with stronger version that performs the same logic.
    - Improve critical connection: Adjust circuit and placement to reduce dealys on path that fail timing.
    - THIS IS WHERE SLEW AND CAPACITANCE VIOLATIONS CAN BE ADDRESSED.

**10: Detailed Placement:** Makes the cell positions physically legal.
    - Each cell sits on allowed row and placement site, valid orientation, and fits without overlapping.

**11: Clock-tree Synthesis (CTS):** Bulds the network that delivers clk to the flip-flops.
    - OpenROAD inserts clock buffers and dividers the connections into branches, with each branch serving a group of clock pins.
    - CTS tries to control the following:
        - Clock Skew: the difference in clock arrival time between flip-flops
        - Insertion delay: The time the clock takes to travel from its source to a flip-flop
        - Slew and Capacitance: Whether each branch has a sufficiently sharp transition and manageable load.

**12: Post-CTS Optimization:** Repairs timing after the clock tree has been built.
    - After CTS, clock now reaches flip-flops at different times
    - OpenROAD checks:
        - _Setup:_ data must arrive before the receiving register's clock edge.
        - _Hold:_ data must remain stable long enough after that edge
        - Post_CTS also checks for any remaining electrical violations.

**13: Global Routing:** OpenROAD divides the layout into regions and estimates how many wires each region can accommodate on each metal layer. It then chooses routes that connect the cells while avoiding crowded areas.
    - The main objective it to plan the path that wires will take between cell pins.
    - Electrical violations may return, but further optimized in later stages.

**14: Routing Optimization:** Imporoves/Optimizes the design using the wire estimates from global routing.
    - Insert of adjust buffers on long/heavily loaded connections.
    - Resize gates where stronger drivers are needed.
    - Repair setup and hold timing affected by estimated wires
    - This can be another opportunity to reduce slew and capacitance violations.

**15: Detailed Routing:** Creates the exact metal wires and vias that connect the cell pins. Must obey the specifications.
    - Checks for unrouted connections, shorts (wires that accidentally connect different nets), and design-rule violations.
    - Takes considerably longer than the rest of the steps in terminal.

**16: Antenna Check:** Subsection of Detailed routing. Serves as an OPTIONAL repair loop when violations are found. After this is done, reroute and recheck the physical design to ensure there are no violations found within.
    - Several passes may be done in order to fix violating nets / failing pins.

**17: Repairs and Reroute:** Repairs timing and electrical violations, then updates the physical wiring for the changed design.
    - Resize drivers and insert buffers to address slew and capacitance violations.
    - Preserve existing hold-delay cells and add delay where needed to repair hold timing while maintaining setup timing.
    - Legalize changed cells, update routing guides, and rerun detailed routing to connect added cells and repair routing geometry violations.
    - Fix any antenna violations with diode insertion.

**18: Violation Verification Extraction:** Extracts resistance and capacitance from the repaired, rerouted design to verify whether the repairs worked.
    - Generate a fresh .SPEF file and run STA with the matching netlist, timing library, and SDC constraints.
    - Recheck setup, hold, slew, capacitance, routing connectivity, router geometry, and antenna violations using the appropriate tools/reports.
    - Repeat repairs, rerouting, and verification if violations remain. This closure check comes before finishing; final extraction follows finishing changes that affect parasitics.

**19: Finishing:** Adds the physical structure needed to complete the layout.
    - Filler cells: Occupy gaps between standard cells and maintain continuity of power rails and well structures along rows.
    - Metal fill: Adds extra metal shapes in sparse areas to improve manufacturing density. Density compliance is not claimed for this project; density verification is skipped.

**20: Parasitic Extraction:** Calculates the resistance and capacitance of the routed connections. Results are stored in .SPEF file, and OpenSTA combines information with final netlist, cell timing libraries, and SDC constraints to check timing again.
    - Demonstrates how actual wiring effects setup/hold slack, signal transition, and capacitive loads.
    - If violations remain, need further work.

**21: GDS Export and Final Verification:**

Export the finished layout to **GDSII before running GDS-based DRC and LVS**. In this project, KLayout combines the finished DEF, technology/cell LEFs, SKY130 cell GDS, and layer map to produce `build/openroad/noc_mesh_finished.gds`. Exporting the file alone does not establish a verification pass. Paths below are relative to `rtl_gds/`.

**DRC — Design Rule Checking**

- **Purpose:** Check whether physical shapes obey the PDK's manufacturing rules: minimum width, spacing, area, contact/via enclosure, and manufacturing grid/angle requirements.
- **Implementation:** KLayout **0.30.12** runs the installed SKY130 deck, `sky130A/libs.tech/klayout/drc/sky130A_mr.drc`, in batch mode against the final `noc_mesh_finished.gds`. This checks the actual routing and standard-cell geometry; a DEF/LEF abstract view alone does not contain every transistor-level shape.
- **Enabled checks:** `feol=true` checks transistor/contact layers; `beol=true` checks interconnect layers; `offgrid=true` checks grid/angle rules. The optional floating-metal group was disabled with `floating_met=false`. Density verification is separate and was skipped.
- **Outputs:** `reports/drc_lvs/noc_mesh_drc_03012.lyrdb` stores any rule-violation markers and their locations. The matching `.log` records the rule settings, execution details, and tool output. The marker count must be checked; process completion alone does not establish a clean result.
- **Verified result:** The saved `.lyrdb` contains **0 markers for the enabled checks**. KLayout 0.30.10 had produced false `li.5` findings on the same standard-cell geometry, so the recorded passing result uses 0.30.12.
- **If a future edit fails DRC:** Inspect the marker in KLayout, repair the relevant source geometry, export an updated GDS, and rerun the affected checks. Check library/checker compatibility when findings occur inside supplied library cells.

**LVS — Layout Versus Schematic**

- **Purpose:** Extract the devices and electrical connections represented by the GDS and compare them with the final design reference. LVS detects missing/extra devices, opens, shorts, incorrect port connections, and device-parameter differences.
- **Runner:** [lvs/run_lvs.sh](../rtl_gds/lvs/run_lvs.sh) coordinates OpenROAD reference generation and KLayout extraction/comparison.
- **Reference generation:** OpenROAD reads `build/openroad/noc_mesh_finished.odb` and runs `write_cdl -include_fillers -masters $MODELS`. The SKY130 HD SPICE library supplies the cell terminal order. The runner produces `build/lvs/noc_mesh_top.cdl` and `noc_mesh_reference.spice`, which includes the matching `sky130_fd_sc_hd.spice` cell definitions. The reference therefore accounts for the final buffers, resized cells, antenna diodes, and physical cells.
- **Decap correction:** OpenROAD classifies decaps as fillers, so its default CDL export omitted **1,068 `sky130_fd_sc_hd__decap_3` instances**. These cells contain transistor devices and must appear in the reference. `-include_fillers` retains them; ordinary empty filler/tap models are handled by normal LVS cleanup.
- **Extraction setup:** [lvs/noc_mesh_lvs.lylvs](../rtl_gds/lvs/noc_mesh_lvs.lylvs) loads the installed SKY130 `libs.tech/klayout/lvs/sky130.lvs` deck with local adaptations. These recognize the antenna-diode substrate connection and preserve diode area/perimeter checks. VPP capacitor extraction is skipped only when its required marker layer is empty. The installed PDK files remain unchanged.
- **Performance fixes:** The checker groups **1,089,511 cell/via references into 2,199 helper groups** in its in-memory layout copy, with at most 512 references per group. Checks preserve the original placements, transforms, properties, shapes, and labels. Passive cells are removed before flattening, avoiding expensive cleanup on very large supply nets. The original GDS is preserved.
- **Port and cache handling:** Actual top-level ports are created before saving extraction, preventing generated internal names from becoming false ports on reload. Physical connectivity is saved in `build/lvs/noc_mesh_connectivity.l2n`. A signature covers the GDS, scripts, PDK deck, cell models, and KLayout version before reuse. Every run rebuilds the reference and repeats comparison; top-level labels, device connections, and device parameters remain checked.
- **Validation:** Known SKY130 cell fixtures passed. Deliberately reversed diode wiring, incorrect diode area, missing decaps, and stale-cache cases failed as expected. Both fresh and cached full-NoC runs passed, with **194 compared circuits matched: 193 cell circuits plus the top-level mesh**.

| LVS output | Purpose |
|---|---|
| `reports/drc_lvs/noc_mesh_lvs_grouped.log` | Phase timings and the explicit `Congratulations! Netlists match.` result |
| `reports/drc_lvs/noc_mesh_grouped.lvsdb` | Detailed layout/reference circuit, net, device, and port comparison |
| `reports/drc_lvs/noc_mesh_grouped_extracted.cir` | Circuit netlist extracted from the layout |
| `reports/drc_lvs/noc_mesh_reference.log` | OpenROAD reference-generation output |

For an optional rerun, from the repository root:

```bash
cd rtl_gds
bash lvs/run_lvs.sh
```

Use `bash lvs/run_lvs.sh --fresh` to force physical re-extraction. The runner returns a failure status on errors/mismatches and clears the previous current-result database before starting a new run. Large generated `.lvsdb` and `.l2n` files are ignored by Git.

**Completed Flow and Documented Limits**

The main RTL-to-GDS flow is **complete for this project's chosen scope**, including the final GDS, enabled geometry DRC, LVS, and nominal routed-wire timing checks. Multi-corner and fill-aware timing remain extensions beyond that scope.

- **Nominal timing:** Stage 23 checked TT, 25°C, 1.8 V using extracted routed-wire RC: setup slack **+9.16 ns**, hold slack **+0.10 ns**, and **0 slew/capacitance violations**.
- **Floating metal fill:** This OpenRCX flow does not model coupling from the added floating `dbFill` rectangles. The current SPEF does not establish fill-aware timing closure.
- **Density:** Verification and experimental density-repair passes were skipped. Stage 23's original filler cells and metal fill remain in the finished GDS; no density-compliance pass is claimed.
- **Saved handoff:** Keep the matching GDS, reference/extracted netlists, SPEF, SDC, ODB/DEF checkpoints, tool versions, scripts, and final reports. If the design changes, regenerate the affected outputs and repeat the relevant checks.

**Current Verification Status**

The numbered flow describes the overall process; these numbers do not correspond one-to-one with the Tcl filenames.

| Check | Current status | Main report |
|---|---|---|
| Enabled geometry DRC | **Passed — 0 markers**, KLayout 0.30.12 | `reports/drc_lvs/noc_mesh_drc_03012.lyrdb` and `.log` |
| LVS | **Passed — 194 compared circuits matched** | `reports/drc_lvs/noc_mesh_grouped.lvsdb` and `noc_mesh_lvs_grouped.log` |
| Nominal routed-wire timing | **Passed — TT 25°C / 1.8 V** | `reports/finishing.log` and `finishing_*.rpt` |
| Density verification | **Skipped — outside the chosen scope** | Not retained |
| Fill-aware timing | **Not verified — documented limitation** | Not generated |

References: [KLayout DRC](https://www.klayout.de/doc/manual/drc_basic.html), [SKY130 process rules](https://skywater-pdk.readthedocs.io/en/main/rules/periphery.html), [KLayout LVS](https://www.klayout.de/doc/manual/lvs_intro.html), [KLayout DRC regression](https://github.com/KLayout/klayout/issues/2423).

**What Was Skipped or Not Completed for Tape-Out**

The completed project demonstrates RTL-to-GDS implementation, selected DRC checks, LVS, and nominal timing. Tape-out readiness would require additional signoff evidence and integration against a specific foundry/shuttle's requirements. The items below were skipped, not modeled, or are not demonstrated in the current flow.

| Item | Current project status | Work needed before a tape-out-ready claim |
|---|---|---|
| **Metal-density verification** | Explicitly skipped; metal fill was inserted without a density-compliance pass. | Verify the applicable minimum/maximum density and local-window rules on the final GDS; repair fill and repeat affected checks. See the [SKY130 process rules](https://skywater-pdk.readthedocs.io/en/main/rules/periphery.html). |
| **Timing across operating conditions** | Checked only at TT, 25°C, 1.8 V with nominal routed-wire RC. | Check setup, hold, slew, and capacitance across the required process, voltage, temperature, and RC corners. Review clock uncertainty, variation allowances, and I/O constraints for the actual chip interface. |
| **Timing with the final metal fill** | Floating `dbFill` coupling was not included in the OpenRCX extraction. | Use an extraction flow that accounts for the final filled layout, then repeat timing/electrical signoff. The existing SPEF covers routed wires. |
| **Power integrity and electromigration** | VDD/VSS connectivity was checked; no IR-drop/current-density signoff is documented. | Analyze voltage drop and wire/via current limits using realistic load currents and supply locations. A connected power grid still needs electrical validation. [OpenROAD power-grid analysis](https://openroad.readthedocs.io/en/latest/main/src/psm/README.html) provides IR-drop and segment-current analysis. |
| **Foundry/shuttle release checks** | The recorded DRC pass covers the enabled rule groups; `floating_met=false`. The local LVS adaptations were tested; foundry/shuttle acceptance is not documented. | Confirm the receiving program's required rule decks, versions, check coverage, and approved exceptions; complete its final prechecks on the exact submitted GDS. Existing DRC/LVS passes remain valid within their recorded scope. |
| **Full-chip and package integration** | The flow implements the NoC core with boundary ports, without a complete standalone-chip I/O/package flow. | Integrate the core into its final chip: pads or bumps, ESD protection, external power/clock/reset connections, package pin mapping, and die-edge/seal structures as required. For an IP block, this work belongs at the containing chip's top level. |
| **Manufacturing-test strategy** | No scan/ATPG or alternative manufacturing-test coverage is documented in this ASIC flow. | Define how fabricated parts will be exercised and screened for defects. Scan/ATPG is one option; the required strategy depends on the final chip and integration plan. See [OpenROAD DFT](https://openroad.readthedocs.io/en/latest/main/src/dft/README.html). |
| **Logic-verification evidence through implementation** | LVS compares the GDS with a reference generated from the final ODB. RTL-to-final-netlist equivalence or post-layout functional verification is not established by that comparison. | Document suitable functional/equivalence checks showing that synthesis and implementation preserve the intended NoC behavior. Formal equivalence is one possible method, not a universal submission requirement. |

These entries identify unverified areas and work outside the chosen project scope; they are not newly reported DRC/LVS failures. The exact release checklist depends on the receiving foundry/shuttle and whether this NoC is delivered as an IP block or integrated into a complete chip.
