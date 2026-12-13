
# 3-Stage Pipelined ML-KEM NTT Butterfly Accelerator: Constant-Time Montgomery Arithmetic on Intel Cyclone V FPGAs

> **Post-Quantum Cryptography & Hardware Security Engineering Project**  
> RTL Design, Self-Checking SVA Verification, and FPGA Implementation (NIST FIPS 203 / Kyber)

[![Language: SystemVerilog](https://img.shields.io/badge/HDL-SystemVerilog%20(IEEE%201800)-blue.svg)]()
[![Verification: ModelSim & SVA](https://img.shields.io/badge/Verification-ModelSim%20%7C%20SVA-brightgreen.svg)]()
[![FPGA: Intel Cyclone V](https://img.shields.io/badge/Target-Intel%20Cyclone%20V%20GX-0071C5.svg)]()
[![Standard: NIST FIPS 203](https://img.shields.io/badge/PQC-ML--KEM%20(q%3D3329)-orange.svg)]()
[![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey.svg)](LICENSE)

A hardware-accelerated, constant-time **Number Theoretic Transform (NTT) Butterfly Core** tailored for the NIST FIPS 203 **ML-KEM** (Module-Lattice Key Encapsulation Mechanism) standard, synthesized and timing-closed on an **Intel Cyclone V GX FPGA**. 

The core implements a **3-stage pipelined Cooley-Tukey radix-2 datapath** over $\mathbb{Z}_{3329}[X]/(X^{256}+1)$ using **radix-$2^{16}$ Montgomery modular reduction** ($q' = 3327$). The repository provides an end-to-end digital hardware design flow: a bit-accurate Python Golden Model, automated test vector generation, a self-checking SystemVerilog testbench with FIFO scoreboards and concurrent assertions (SVA), and automated Quartus Prime synthesis scripts.

| Technical Parameter | Specification Details |
| :--- | :--- |
| **👤 Author** | **Giovanni Del Bianco** |
| **🔐 Cryptographic Standard** | **NIST FIPS 203 (ML-KEM)** — Ring $\mathcal{R}_q = \mathbb{Z}_{3329}[X]/(X^{256}+1)$, $\zeta = 17$ |
| **💻 Hardware Description** | **SystemVerilog (IEEE 1800 Standard)** — Parameterized & Synthesizable RTL |
| **🛠️ Co-Design & Verification** | **Python 3 Golden Model**, **ModelSim**, FIFO Scoreboard & **SVA** ($1220/1220$ PASS) |
| **⚙️ Synthesis & STA Toolchain** | **Intel Quartus Prime Lite v25.1std.0**, TimeQuest STA |
| **🎯 Target Silicon** | **Intel Cyclone V GX FPGA (`5CGXFC9D6F27C7`)** |
| **⏱️ Worst-Case Clock ($F_{\max}$)** | **67.65 MHz** ($0^\circ\text{C}$ Slow Corner) / **69.55 MHz** ($85^\circ\text{C}$ Slow Corner) |
| **🚀 Steady-State Throughput** | **67.65 MOPS** ($1\text{ butterfly/cycle}$) — Full 256-pt ML-KEM NTT in **$13.27\ \mu\text{s}$** |
| **📊 Silicon Footprint** | **99 ALMs ($< 1\%$)**, **93 Registers**, **3 Embedded DSP Blocks**, **0 M10K bits** |
| **🛡️ Side-Channel Hardening** | **100% Constant-Time Datapath** (zero data-dependent branches or variable latency) |



## 🚨 The Architectural Challenge: Division-Free Modular Arithmetic & Side-Channel Safety

### 1. The Computational Bottleneck in Lattice-Based PQC
In ML-KEM, polynomial multiplication over $\mathcal{R}_q = \mathbb{Z}_{3329}[X]/(X^{256}+1)$ dominates execution time. Transforming polynomials into the NTT domain reduces multiplication complexity from $\mathcal{O}(n^2)$ to $\mathcal{O}(n \log n)$, relying on repeated execution of the **radix-2 Cooley-Tukey butterfly**:

$$T = (B \cdot W) \bmod 3329, \qquad U = (A + T) \bmod 3329, \qquad V = (A - T) \bmod 3329$$

Implementing trial division by $q = 3329$ directly in hardware incurs severe combinational depth and ALM saturation, while data-dependent reduction loops expose the core to **timing side-channel attacks**.

### 2. Division-Free Montgomery Reduction ($R = 2^{16}$)
To eliminate division hardware and guarantee deterministic execution, the datapath adopts **unsigned radix-$2^{16}$ Montgomery modular reduction**. By pre-scaling twiddle factors into the Montgomery domain ($W_{\text{Mont}} = W_{\text{std}} \cdot 2^{16} \bmod 3329$), the product $T = \text{MontMul}(B, W_{\text{Mont}})$ directly outputs a standard-domain coefficient in $[0, 3328]$ without runtime domain conversions.

Using the negative modular inverse $q' = -q^{-1} \bmod 2^{16} = 65536 - 62209 = 3327$, the integer product $t = B \cdot W_{\text{Mont}}$ is reduced via bit-slicing and integer multiplications:

```mermaid
graph LR
    subgraph S1 [Stage 1: Integer Product]
        direction TB
        IN1["B_in [11:0]<br>W_in [15:0]"] --> MUL1["16x16 Multiplier<br>t = B * W_Mont"]
        MUL1 --> REG1["t_stage1_reg [31:0]"]
    end

    subgraph S2 [Stage 2: Montgomery Reduction]
        direction TB
        REG1 --> MUL2["m = (t[15:0] * 3327) mod 2^16"]
        MUL2 --> MUL3["u = (t + m * 3329) >> 16"]
        MUL3 --> SUB1["Constant-Time Mux<br>(u >= 3329) ? u - 3329 : u"]
        SUB1 --> REG2["t_stage2_reg [11:0]"]
    end

    subgraph S3 [Stage 3: Modular Add/Sub]
        direction TB
        REG2 --> ADD["U = (A_d2 + T) mod 3329"]
        REG2 --> SUB2["V = (A_d2 - T) mod 3329"]
        ADD --> OUT["U_out [11:0]<br>V_out [11:0]"]
        SUB2 --> OUT
    end

    style S1 fill:#ebf8ff,stroke:#3182ce,stroke-width:2px;
    style S2 fill:#fffaf0,stroke:#dd6b20,stroke-width:2px;
    style S3 fill:#f0fff4,stroke:#38a169,stroke-width:2px;

```

* **Zero-Cost Modulo & Shift:** The $\bmod\,2^{16}$ operation is wired directly to the lower 16 bits (`[15:0]`), while exact division by $2^{16}$ corresponds to bit-slicing (`[28:16]`).
* **Constant-Time Execution:** Both the final Montgomery reduction ($u - 3329$) and the butterfly modular addition/subtraction evaluate both candidate branches in parallel and select the valid result via deterministic multiplexers—preventing timing leakage.


## 🛡️ System Architecture & Pipeline Synchronization

### 1. Three-Stage Pipelined Datapath (`ntt_butterfly_pipeline`)

The top-level module `ntt_butterfly_pipeline` partitions the arithmetic chain across three synchronous pipeline stages to break the combinational critical path while sustaining a steady-state throughput of **1 butterfly result per clock cycle**:

The design is organized into modular, parameterized SystemVerilog units inside `db/`:

* **`montgomery_multiplier` (`PIPELINED = 1'b1`):** Implements Stages 1 and 2, mapping the three integer multiplications onto **3 dedicated Cyclone V DSP blocks** separated by `t_stage1_reg` (32-bit) and `t_stage2_reg` (12-bit).
* **`modular_add_sub`:** Implements Stage 3, computing $U = (A + T) \bmod 3329$ and $V = (A - T) \bmod 3329$ concurrently in combinational logic before final output registration.
* **Operand Deskewing & Control Shift Chain:** Because $B \cdot W_{\text{Mont}}$ takes two clock cycles to traverse `montgomery_multiplier`, operand `A_in` is delayed through a two-stage shift register chain (`a_stage1_reg` $\rightarrow$ `a_stage2_reg`) so that $A$ and $T$ reach Stage 3 in exact temporal alignment. Simultaneously, `valid_in` propagates through a 3-flip-flop delay line (`valid_stage1_reg` $\rightarrow$ `valid_stage2_reg` $\rightarrow$ `valid_out`), cleanly propagating idle bubbles (`valid_in = 0`) without stalling or corrupting in-flight data.

### 2. Top-Level Interface Specifications

The core exposes a lightweight, backpressure-free streaming interface (`68` total I/O bits, virtualized to `67` virtual pins + `1` physical `clk` pin during core STA):

| Signal Name | Direction | Width | Protocol & Hardware Function |
| --- | --- | --- | --- |
| `clk` | Input | 1 | System clock (rising-edge triggered). |
| `rst_n` | Input | 1 | Asynchronous active-low reset (clears all pipeline and output registers). |
| `valid_in` | Input | 1 | Input data valid flag (`1'b1` when `A_in`, `B_in`, `W_in` are stable). |
| `A_in` | Input | 12 | Standard-domain input coefficient $A \in [0, 3328]$. |
| `B_in` | Input | 12 | Standard-domain input coefficient $B \in [0, 3328]$. |
| `W_in` | Input | 16 | Pre-scaled Montgomery twiddle factor $W_{\text{Mont}} \in [0, 3328]$. |
| `valid_out` | Output | 1 | Output valid flag (`1'b1` exactly **3 clock cycles** after `valid_in`). |
| `U_out` | Output | 12 | Upper butterfly output $U = (A + T) \bmod 3329 \in [0, 3328]$. |
| `V_out` | Output | 12 | Lower butterfly output $V = (A - T) \bmod 3329 \in [0, 3328]$. |


## 💻 Co-Verification Framework: Python Golden Model & SVA

### 1. Bit-Accurate Python Golden Model (`model/`)

To establish an independent mathematical reference, a bit-accurate software model was developed in Python (`montgomery.py`, `ntt_butterfly_model.py`, `generate_vectors.py`). Rather than relying on abstract modulo operators, the model mirrors exact hardware bit-widths, truncations, and conditional subtractions, cross-checking every output against ideal arithmetic over $\mathbb{Z}_{3329}$ before exporting hexadecimal test vector (`.tv`) files.

```mermaid
graph LR
    subgraph SW [Python Golden Model]
        M1["montgomery.py<br>(q=3329, q'=3327)"] --> M2["ntt_butterfly_model.py<br>(100% Math Equivalence)"]
        M2 --> M3["generate_vectors.py"]
    end

    subgraph TV [Test Vector Artifacts]
        F1["basic.tv (24 vecs)<br>boundary.tv (86 vecs)<br>random.tv (1000 vecs)"]
    end

    subgraph HW [ModelSim Self-Checking TB]
        TB["tb_ntt_butterfly_pipeline.sv<br>(FIFO Scoreboard + Bubble Injection)"]
        SVA["assertions.sv<br>(Concurrent SVA Properties)"]
        TB <--> SVA
    end

    M3 -- "Exports Hex Vectors" --> TV
    TV -- "$fscanf Runtime Load" --> TB
    TB -- "1220 / 1220 Transactions" --> PASS(["STATUS: PASS (0 Errors)"])

    style SW fill:#fdf2f8,stroke:#db2777,stroke-width:1px;
    style TV fill:#fffaf0,stroke:#dd6b20,stroke-width:1px;
    style HW fill:#f0fdf4,stroke:#16a34a,stroke-width:1px;
    style PASS fill:#f0fff4,stroke:#38a169,stroke-width:2px;

```

### 2. Self-Checking Scoreboard & Concurrent Assertions (`tb/`)

The SystemVerilog verification environment (`tb_ntt_butterfly_pipeline.sv`) pairs a dynamic **FIFO Scoreboard** with a bound **SystemVerilog Assertions (`assertions.sv`)** checker module:

```systemverilog
// Concurrent SVA properties enforcing protocol invariants on every clock edge
property p_valid_propagation;
    @(posedge clk) disable iff (!rst_n)
    valid_in |-> ##3 valid_out; // Strictly enforces 3-cycle pipeline latency
endproperty

property p_output_range;
    @(posedge clk) disable iff (!rst_n)
    valid_out |-> ((U_out < 12'd3329) && (V_out < 12'd3329)); // Modular range bound
endproperty

property p_no_unknown_outputs;
    @(posedge clk) disable iff (!rst_n)
    valid_out |-> (!$isunknown({U_out, V_out})); // Catches floating X/Z states
endproperty

```

* **Comprehensive Coverage (`1,220` Verified Transactions):** The testbench validates `basic.tv` ($24$ identity/root vectors), `boundary.tv` ($86$ overflow/underflow corner cases around $\{0, 1, 3327, 3328\}$), and `random.tv` ($1000$ uniform random triplets) both in **continuous back-to-back streaming** (`insert_gaps = 0`) and **intermittent bubble streaming** (`insert_gaps = 1`), achieving **0 errors and 0 SVA violations**.



## 📊 FPGA Synthesis & Static Timing Analysis (Intel Cyclone V)

The design was synthesized and routed in **Intel Quartus Prime Lite v25.1std.0** targeting the **Cyclone V GX (`5CGXFC9D6F27C7`)** FPGA with virtualized data/control I/Os (`67` virtual pins, `1` physical clock pin). Iterative `.sdc` constraint tuning achieved full **Timing Closure** across both slow-process thermal corners ($T_{\text{clk}} = 15.200\text{ ns}$).

### 1. Post-Fitting Resource Utilization

| FPGA Resource | Used | Available | Utilization | Architectural Notes |
| --- | --- | --- | --- | --- |
| **Logic Utilization (ALMs)** | **99** | 113,560 | **< 1%** | Compact combinational add/sub & reduction muxes |
| **Total Registers (Flip-Flops)** | **93** | — | **< 0.1%** | Pipeline regs (`t_stage1/2`) + `A` deskewing chain |
| **Embedded DSP Blocks** | **3** | 342 | **< 1%** | Dedicated multipliers for $B\cdot W$, $t\cdot 3327$, $m\cdot 3329$ |
| **Block Memory Bits (M10K)** | **0** | 12,492,800 | **0%** | Pure register/DSP datapath |
| **Physical / Virtual Pins** | **1 / 67** | 378 | **< 1%** | Isolates core timing from external package I/O buffers |

### 2. Multi-Corner Static Timing Analysis (STA) & Efficiency

| Timing & Performance Metric | Slow 1100mV $85^\circ\text{C}$ | Slow 1100mV $0^\circ\text{C}$ (Worst-Case) |
| --- | --- | --- |
| **Maximum Frequency ($F_{\max}$)** | **69.55 MHz** | **67.65 MHz** |
| **Minimum Clock Period ($T_{\min}$)** | $14.378\text{ ns}$ | $14.783\text{ ns}$ |
| **Setup Slack ($T_{\text{clk}} = 15.200\text{ ns}$)** | **+0.822 ns** | **+0.417 ns** |
| **Hold Slack** | **+0.465 ns** | **+0.324 ns** |
| **End Point TNS** | `0.000 ns` | `0.000 ns` |
| **Steady-State Throughput** | **69.55 MOPS** | **67.65 MOPS** |
| **Area Efficiency ($E = \text{MOPS}/\text{ALM}$)** | $0.703\text{ MOPS/ALM}$ | **$0.683\text{ MOPS/ALM}$** |

> **Full ML-KEM NTT Performance:** Executing a complete $256$-point ML-KEM NTT ($7$ incomplete layers $\times 128 = 896$ butterfly operations) under continuous streaming requires $(896 + 3 - 1) = 898$ clock cycles, completing in **$13.27\ \mu\text{s}$** at the worst-case $0^\circ\text{C}$ clock rate ($67.65\text{ MHz}$).



## 🚀 Quick Start: Reproducing Simulation & Synthesis

### 1. Run Python Golden Model & Generate Test Vectors

```bash
cd model
python montgomery.py           # Verifies Montgomery reduction constants (q' = 3327)
python ntt_butterfly_model.py  # Verifies 100% bit-level equivalence vs. Z_3329 math
python generate_vectors.py     # Generates basic.tv, boundary.tv, and random.tv in modelsim/tv/

```

### 2. Run Self-Checking Simulation in ModelSim

```bash
cd modelsim
python clean.py
python build.py                # Generates proj.mpf including db/ and tb/ sources

```

Open `modelsim/proj.mpf` in **ModelSim** (`File -> Open Project...`), compile all files (`Compile -> Compile All`), and run in the Transcript console:

```tcl
vsim -voptargs=+acc work.tb_ntt_butterfly_pipeline
do wave/wave_pipeline.do
run -all

```

### 3. Synthesize & Run STA in Intel Quartus Prime

```bash
cd quartus
python clean.py
python build.py                # Enter 'ntt_butterfly_pipeline' when prompted for top-level entity

```

Open the generated `.qpf` project in **Intel Quartus Prime**, apply virtual pins via `Tools -> Tcl Scripts... -> constr/automatic_virtual_pin.tcl`, and run `Processing -> Start Compilation`.


## 📂 Repository Structure

```text
.
├── assets/                          # Architecture diagrams & Quartus RTL Viewer captures
│   ├── ntt_pipeline_arch.png
│   └── quartus_rtl_viewer.png
├── db/                              # Synthesizable SystemVerilog RTL modules
│   ├── modular_add_sub.sv           # Constant-time parallel modular adder/subtractor
│   ├── montgomery_multiplier.sv     # Parameterized radix-2^16 Montgomery multiplier
│   └── ntt_butterfly_pipeline.sv    # Top-level 3-stage pipelined NTT butterfly core
├── doc/                             # Complete technical report (LaTeX-compiled PDF)
│   └── ML_KEM_NTT_Butterfly_Report.pdf
├── model/                           # Bit-accurate Python Golden Model & TV generator
│   ├── montgomery.py
│   ├── ntt_butterfly_model.py
│   └── generate_vectors.py
├── modelsim/                        # Automated ModelSim verification workspace
│   ├── tv/                          # Generated hexadecimal test vectors (.tv)
│   ├── wave/                        # Pre-configured waveform format scripts (.do)
│   ├── build.py
│   └── clean.py
├── quartus/                         # Intel Quartus Prime synthesis & STA workspace
│   ├── constr/
│   │   ├── automatic_virtual_pin.tcl
│   │   └── constraints.sdc          # Calibrated 15.200 ns SDC timing constraints
│   ├── build.py
│   ├── clean.py
│   └── quartus.build
├── tb/                              # Self-checking SystemVerilog testbench & SVA
│   ├── assertions.sv
│   └── tb_ntt_butterfly_pipeline.sv
├── .gitignore
├── LICENSE
└── README.md

```



## 🧼 Engineering Takeaways & Future Extensions

* **28 nm Temperature Inversion Awareness:** Multi-corner Static Timing Analysis on the Cyclone V node confirmed that the **Slow 1100mV $0^\circ\text{C}$** corner ($67.65\text{ MHz}$) is slower than the $85^\circ\text{C}$ corner ($69.55\text{ MHz}$) due to increased MOSFET threshold voltage ($V_{\text{th}}$) at low temperatures. Calibrating SDC constraints specifically against the $0^\circ\text{C}$ model ensured positive slack (`+0.417 ns`) across the entire industrial temperature range.
* **Critical Path Bottleneck & 4-Stage Roadmap:** While Stage 1 ($B \cdot W_{\text{Mont}}$) and Stage 3 (`modular_add_sub`) close timing with substantial margin, Stage 2 still cascades two sequential DSP multiplications ($m = t_{[15:0]} \cdot 3327$ followed by $m \cdot 3329$). Inserting one additional pipeline boundary between these two reduction products would balance all stages and push $F_{\max}$ beyond **130 MHz** on the same Cyclone V fabric.
* **Constant-Time Verification Discipline:** Combining FIFO scoreboards with concurrent SVA properties (`##3` latency checks, modular range assertions, and `$isunknown` guards) proved essential to verify bubble propagation (`valid_in = 0`) and guarantee zero timing leakage across corner cases.



## 📜 License

This project is released under the **MIT License**. See [LICENSE](https://www.google.com/search?q=LICENSE) for details.
