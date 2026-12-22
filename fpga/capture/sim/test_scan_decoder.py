import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge, FallingEdge, ReadOnly
from utils import test_start, runner

@cocotb.test()
async def first_test(dut):
    await test_start(dut)

    # careful about types (cocotb likes ints)

#     A few pixels with known projector columns.
# All 13 patterns, with gray_in set dark or bright from each column's Gray bit.
# Read back via rd_addr, checking that the code equals the column and valid = 1.
# One low-contrast pixel, which should come out with valid = 0.

    # input wire valid_in,
    # input wire [8:0] h_in,
    # input wire [7:0] v_in,
    # input wire [7:0] gray_in,
    # input wire en, 
    # input wire [1:0] phase, // 00 for a black frame, 11 for a white frame, else regular frame
    # input wire [3:0] bit_idx,
    # input wire [15:0] rd_addr,
    # output logic [11:0] rd_data
    
    dut.valid_in.value = 0 

    h_in_v_in_pairs = [(102, 35), (51, 52), (0, 0), (200, 100)]
    proj_cols = [52, 14, 105, 300]
    # proj_col_gray_dec = [46, 9, 93]
    proj_col_gray_bin = [[0, 0, 0, 0, 0, 1, 0, 1, 1, 1, 0], [0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 1], [0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1],
                         [0, 0, 1, 1, 0, 1, 1, 1, 0, 1, 0]]

    expected_valid = [1, 1, 1, 0]
    black_vals = [0, 0, 0, 100]
    white_vals = [255, 255, 255, 103]

    outputs = []
    phase = [0, 3]
    for _ in range(11):
        phase.append(2)

    dut.en.value = 1
    dut.thresh.value = 5

    for i in range(len(h_in_v_in_pairs)):
        dut.h_in.value = h_in_v_in_pairs[i][0]
        dut.v_in.value = h_in_v_in_pairs[i][1]
        


        dut.gray_in.value = black_vals[i]
        dut.phase.value = phase[0]
        dut.valid_in.value = 1
        await FallingEdge(dut.clk)
        dut.valid_in.value = 0
        await ClockCycles(dut.clk, 5)
        await FallingEdge(dut.clk)
        
        dut.gray_in.value = white_vals[i]
        dut.phase.value = phase[1]
        dut.valid_in.value = 1
        await FallingEdge(dut.clk)
        dut.valid_in.value = 0
        await ClockCycles(dut.clk, 5)
        await FallingEdge(dut.clk)
        
        for j in range(len(phase) - 2):
            dut.gray_in.value = white_vals[i] if proj_col_gray_bin[i][j] else black_vals[i]
            dut.phase.value = phase[j + 2]
            dut.bit_idx.value = 10 - j
            dut.valid_in.value = 1
            await FallingEdge(dut.clk)
            dut.valid_in.value = 0
            await ClockCycles(dut.clk, 5)
            await FallingEdge(dut.clk)

    dut.en.value = 0

    wrong = 0

    for i in range(len(h_in_v_in_pairs)):
        dut.rd_addr.value = 320 * h_in_v_in_pairs[i][1] + (319 - h_in_v_in_pairs[i][0])
        await ClockCycles(dut.clk, 3)
        await FallingEdge(dut.clk)
        code = int(dut.rd_data.value) >> 1
        valid = int(dut.rd_data.value) & 1
        if valid != expected_valid[i]:
            wrong = wrong + 1
        if expected_valid[i] == 1 and code != proj_cols[i] >> 2:
            wrong = wrong + 1

    print("wrong")
    print(wrong)


    await ClockCycles(dut.clk, 5)
    await FallingEdge(dut.clk)




if __name__ == "__main__":
    MODULE_NAME = "scan_decoder" # change this to the name of your module
    MODULE_DEPENDENCIES = ["graycode_decoder.sv", "xilinx_true_dual_port_read_first_2_clock_ram.v"]
    PARAMETERS = {}
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)