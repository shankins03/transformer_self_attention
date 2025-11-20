# Transformer Self-Attention Head - FPGA Implementation

## Executive Summary

**What**: Hardware accelerator for transformer self-attention mechanism  
**Technology**: SystemVerilog RTL, FPGA-ready, synthesized and verified to 10ns clock  
**Key Achievement**: Implements full attention computation pipeline (Q, K, V, Score, Attention matrices) with optimized memory access patterns  
**Relevance**: Demonstrates FPGA design skills applicable to space-grade AI inference systems

**Synthesis Results**:
- Meets timing at 10ns clock period (100 MHz)
- Optimized memory bandwidth utilization
- Comprehensive testbench with 4 test vectors (all passing)
- Detailed timing and area reports available

## Overview

This project implements a **Scaled Dot Product Attention Head** for transformer neural networks in SystemVerilog, designed for FPGA deployment. The design performs the core attention mechanism computation used in transformer architectures, interfacing with multiple SRAM memories to efficiently compute attention scores and weighted value outputs. The design has been **synthesized and verified** with comprehensive testbenches.

## Quick Start

1. **View the Design**: `rtl/dut.sv` - Main SystemVerilog implementation
2. **Run Tests**: `cd run && make eval` - Executes all test vectors
3. **Check Results**: Test results are generated during simulation (see Testing section)
4. **Synthesis**: `cd synthesis && make all CLOCK_PER=10` - Generates timing/area reports

## Key Features

- **Efficient Memory Access**: Optimized SRAM addressing patterns for matrix operations
- **Pipelined Computation**: Overlapped computation phases for improved throughput
- **Scalable Design**: Supports variable matrix dimensions (configurable at runtime)
- **Handshake Protocol**: Ready/valid interface for flow control
- **Integer Arithmetic**: 32-bit integer precision for deterministic results
- **Synthesized & Verified**: Complete design flow from RTL to gate-level with timing closure

## Synthesis Results

- **Clock Period**: 10ns (100 MHz target frequency)
- **Timing**: Meets setup/hold requirements (see `synthesis/reports/timing_max_slow.rpt`)
- **Area**: Detailed cell breakdown available in `synthesis/reports/cell_report_final.rpt`
- **Verification**: All 4 test vectors pass (comprehensive testbench validation)
- **Design Status**: ✅ Synthesized, ✅ Timing closed, ✅ Functionally verified

## Architecture

### Core Functionality

The design implements the scaled dot-product attention mechanism, which computes:

```
Attention(Q, K, V) = softmax(QK^T / √d_k) × V
```

Where:
- **Q** (Query): Input matrix transformed by query weights
- **K** (Key): Input matrix transformed by key weights  
- **V** (Value): Input matrix transformed by value weights

### Computation Pipeline

The hardware performs the following matrix operations in sequence:

1. **Query Matrix (Q)**: `Q = Input × W_Q`
2. **Key Matrix (K)**: `K = Input × W_K`
3. **Value Matrix (V)**: `V = Input × W_V`
4. **Score Matrix (S)**: `S = Q × K^T`
5. **Attention Matrix (Z)**: `Z = S × V`

### Memory Interface

The design interfaces with **four SRAM memories**:

- **Input SRAM**: Stores the input feature matrix
- **Weight SRAM**: Stores the weight matrices (W_Q, W_K, W_V)
- **Result SRAM**: Stores intermediate and final results (Q, K, V, S, Z)
- **Scratchpad SRAM**: Used for temporary storage during computation

### State Machine

The design uses a finite state machine (FSM) with the following states:

- `IDLE`: Waiting for computation request
- `SIZE`: Reading matrix dimensions
- `READ`: Performing matrix multiplication (Q, K, V computation)
- `WAIT`: Synchronization state between computation phases
- `PREP`: Preparing for score matrix computation
- `DEL_READ`: Reading from result and scratchpad for score computation
- `WRITE`: Writing score matrix results
- `WAIT2`: Synchronization for attention matrix computation
- `DEL_READ2`: Reading for attention matrix computation
- `WRITE2`: Writing final attention matrix results
- `DONE`: Computation complete

### Computation Flow Overview

The hardware executes the attention mechanism in four main phases:

1. **Matrix Dimension Setup** (SIZE state): Reads matrix dimensions and calculates sizes
2. **Q, K, V Computation** (READ/WAIT states): Sequentially computes Query, Key, and Value matrices using MAC operations
3. **Score Matrix Computation** (PREP/DEL_READ/WRITE states): Computes `Score = Q × K^T`
4. **Attention Matrix Computation** (WAIT2/DEL_READ2/WRITE2 states): Computes final `Attention = Score × V`

The design uses optimized address generation for efficient row-major and column-major memory access patterns. See [Detailed Design Documentation](#detailed-design-documentation) for complete state machine and address generation details.

#### Memory Layout in Result SRAM
```
Address Range              Content
─────────────────────────────────────────────────
0 to Num_C_values-1        Query Matrix (Q)
Num_C_values to 2×Num_C_values-1    Key Matrix (K)
2×Num_C_values to 3×Num_C_values-1  Value Matrix (V)
3×Num_C_values to 3×Num_C_values+Num_S_values-1  Score Matrix (S)
3×Num_C_values+Num_S_values to end   Attention Matrix (Z)
```

### Datapath

The design implements a **Multiply-Accumulate (MAC)** unit that:
- Performs 32-bit integer matrix multiplications
- Accumulates partial products for dot product computation
- Handles address generation for row/column traversal
- Manages data flow between SRAMs and computation units

#### MAC Operation Modes
- **Mode 001**: `accum_result += A_data × B_data` (for Q, K, V computation)
- **Mode 011**: `accum_result += C_data × scratch_data` (for Score and Attention computation)
- **Mode 000**: Clear accumulator
- **Mode 010**: Hold accumulator value

#### Address Update Modes
Each SRAM address generator supports multiple update modes:
- **000**: Reset to zero
- **001**: Hold current address
- **010**: Increment by 1
- **011**: Decrement by row/column size (wrap to next row/column)
- **100/101/110/111**: Special modes for matrix traversal and phase transitions

## Project Structure

```
ece564_transformer_self_attention/
├── rtl/
│   ├── dut.sv              # Main design module (MyDesign)
│   └── common.vh           # Common definitions (SRAM parameters)
├── testbench/
│   ├── testbench.sv        # Testbench with SRAM models
│   └── sram.sv             # SRAM behavioral model
├── inputs/
│   ├── proj_int_test_self_attn_*_input.dat    # Input test vectors
│   ├── proj_int_test_self_attn_*_weight.dat   # Weight test vectors
│   └── proj_int_test_self_attn_*_result.dat   # Expected results
├── synthesis/              # Synthesis scripts and reports
├── run/                    # Simulation scripts and logs
└── scripts/                # Test vector generation scripts
```

## Interface Signals

### System Signals
- `clk`: System clock
- `reset_n`: Active-low reset

### Control Signals
- `dut_valid`: Input valid signal (initiates computation)
- `dut_ready`: Output ready signal (indicates design is ready for new computation)

### SRAM Interfaces
Each SRAM interface includes:
- `write_enable`: Write enable signal
- `write_address`: Write address (16-bit)
- `write_data`: Write data (32-bit)
- `read_address`: Read address (16-bit)
- `read_data`: Read data (32-bit)

## Building and Simulation

### Prerequisites
- ModelSim or compatible SystemVerilog simulator
- Synopsys Design Compiler (for synthesis)

### Setup
```bash
source setup.sh
```

### Compilation
```bash
cd run/
make build-dw
make build
```

### Simulation
```bash
# Interactive simulation
make debug

# Headless evaluation
make eval
```

### Synthesis
```bash
cd synthesis/
make all CLOCK_PER=10  # 10ns clock period
```

## Testing

The testbench validates:
- Query matrix (Q) computation
- Key matrix (K) computation
- Value matrix (V) computation
- Score matrix (S = QK^T) computation
- Attention matrix (Z = SV) computation

**Test Coverage**: 4 comprehensive test vectors covering various matrix dimensions. Test results are generated during simulation execution. Run `make eval` in the `run/` directory to execute all tests.

## Technical Specifications

- **Data Width**: 32 bits
- **Address Width**: 16 bits
- **Precision**: Integer arithmetic
- **Matrix Support**: Variable dimensions (read from input)
- **Clock Domain**: Single synchronous clock domain

## Applications

This design is suitable for:
- Edge AI accelerators
- Real-time inference systems
- Low-latency transformer inference
- FPGA-based neural network accelerators
- Space-grade computing systems (with appropriate hardening)

## Space-Grade Design Considerations

This design demonstrates principles critical for space applications:

- **Deterministic Execution**: Integer arithmetic ensures reproducible results (critical for radiation-hardened systems where floating-point errors can compound)
- **Memory Efficiency**: Optimized SRAM access patterns minimize power consumption, essential for power-constrained space systems
- **Comprehensive Verification**: Extensive testbench validates all computation phases, ensuring reliability under various input conditions
- **Modular Architecture**: Clean separation between control and datapath enables future hardening techniques (TMR, error correction codes, scrubbing)
- **Real-time Capable**: Pipelined design supports low-latency inference requirements for autonomous space systems
- **Single Clock Domain**: Synchronous design simplifies timing analysis and reduces metastability risks

**Future Hardening Considerations**:
- Triple Modular Redundancy (TMR) for critical state machines
- Error Detection and Correction (EDAC) for SRAM interfaces
- Configuration scrubbing for FPGA configuration memory
- Radiation-tolerant cell libraries for ASIC implementation

## Design Highlights

1. **Efficient Matrix Multiplication**: Optimized address generation for row-major and column-major access patterns
2. **Memory Bandwidth Optimization**: Overlapped computation and memory access phases
3. **Deterministic Execution**: Integer arithmetic ensures reproducible results
4. **Modular Architecture**: Clean separation between control and datapath

## Future Enhancements

Potential improvements for production deployment:
- Floating-point support
- Softmax normalization unit
- Multi-head attention support
- Pipeline depth optimization
- Error detection and correction

## License

This project was developed following North Carolina State University's ECE564 ASIC / FPGA design with Verilog course. It uses licenses for questa and references standard libraries.

---

## Detailed Design Documentation

This section provides comprehensive details for technical reviewers and implementers.

### Detailed Computation Flow

The hardware executes the attention mechanism in the following sequence:

#### Phase 1: Matrix Dimension Setup
1. **IDLE → SIZE**: When `dut_valid` is asserted, the design transitions to SIZE state
2. **SIZE State**: 
   - Reads matrix dimensions from Input SRAM (address 0): `Arows`, `Acols` from input, `Bcols` from weight
   - Calculates matrix sizes:
     - `Num_C_values = Arows × Bcols` (size of Q, K, V matrices)
     - `Num_B_values = Acols × Bcols` (size of each weight matrix)
     - `Num_S_values = Arows × Arows` (size of score matrix)
   - Waits until `have_sizes` flag is set, then transitions to READ

#### Phase 2: Query, Key, and Value Matrix Computation
3. **READ State**: Performs three sequential matrix multiplications:
   - **Query Matrix (Q)**: `Q = Input × W_Q^T`
     - Reads input matrix row-by-row from Input SRAM
     - Reads weight matrix W_Q (transposed) from Weight SRAM
     - Uses MAC unit: `accum_result += A_data × B_data` for each element
     - Writes Q matrix to Result SRAM (addresses 0 to Num_C_values-1)
   
   - **Key Matrix (K)**: `K = Input × W_K^T`
     - Continues from Q computation end address
     - Reads W_K weights starting at `Total_Weight_Count = Num_B_values`
     - Writes K matrix to Result SRAM (addresses Num_C_values to 2×Num_C_values-1)
   
   - **Value Matrix (V)**: `V = Input × W_V^T`
     - Continues from K computation end address
     - Reads W_V weights starting at `Total_Weight_Count = 2×Num_B_values`
     - Writes V matrix to Result SRAM (addresses 2×Num_C_values to 3×Num_C_values-1)
   
   - Address generation:
     - `A_addr`: Increments for row traversal, wraps to next row when `row_counter >= Acols`
     - `B_addr`: Increments for column traversal, resets when switching weight matrices
     - `C_addr`: Increments for writing results, tracks completion with `c_full` flag

4. **WAIT State**: 
   - Synchronizes between Q/K/V computation phases
   - Updates `Total_Weight_Count` to point to next weight matrix
   - Resets address pointers for next matrix multiplication
   - Transitions back to READ for next matrix (K or V), or to PREP after V is complete

#### Phase 3: Score Matrix Computation (Q × K^T)
5. **PREP State**: 
   - Prepares for score matrix computation
   - Initializes scratchpad read address to `Num_C_values` (start of K matrix in result SRAM)
   - Transitions to DEL_READ

6. **DEL_READ State**: 
   - Computes `Score = Q × K^T`
   - Reads Q matrix from Result SRAM (addresses 0 to Num_C_values-1)
   - Reads K matrix from Result SRAM (addresses Num_C_values to 2×Num_C_values-1)
   - Uses MAC unit: `accum_result += C_data × scratch_data`
   - Writes intermediate results to Scratchpad SRAM
   - Address generation:
     - `C_read_addr`: Traverses Q matrix row-by-row
     - `scratch_read_addr`: Traverses K matrix column-by-column (transpose access)
   - When row complete (`row_counter >= Bcols`), transitions to WRITE

7. **WRITE State**: 
   - Writes accumulated score values to Result SRAM
   - Score matrix stored at addresses 3×Num_C_values to 3×Num_C_values+Num_S_values-1
   - Checks if score computation complete (`s_comp` flag)
   - If complete, transitions to WAIT2; otherwise continues DEL_READ

#### Phase 4: Attention Matrix Computation (Score × V)
8. **WAIT2 State**: 
   - Prepares for final attention matrix computation
   - Sets `C_read_addr` to start of Score matrix (3×Num_C_values)
   - Sets `scratch_read_addr` to start of V matrix (2×Num_C_values)
   - Transitions to DEL_READ2

9. **DEL_READ2 State**: 
   - Computes `Attention = Score × V`
   - Reads Score matrix from Result SRAM (row-by-row)
   - Reads V matrix from Result SRAM (column-by-column)
   - Uses MAC unit: `accum_result += C_data × scratch_data`
   - Address generation handles row/column traversal with proper wrapping
   - When computation complete (`row_counter >= Arows` and `col_counter >= Bcols`), transitions to WRITE2

10. **WRITE2 State**: 
    - Writes final attention matrix to Result SRAM
    - Attention matrix stored at addresses 3×Num_C_values+Num_S_values to end
    - Checks completion flag `z_comp`
    - When complete, transitions to IDLE and asserts `dut_ready`

---

**Note**: This implementation demonstrates hardware acceleration of transformer attention mechanisms, relevant for FPGA-based AI inference systems.
