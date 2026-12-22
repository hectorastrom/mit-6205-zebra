import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge, FallingEdge, ReadOnly
from utils import test_start, runner

@cocotb.test()
async def first_test(dut):
    await test_start(dut)

    # careful about types (cocotb likes ints)

    
    # module graycode_generator (
    #     input wire clk,
    #     input wire rst,
    #     input wire [10:0] h_count,
    #     input wire graycode_index [3:0],
    #     input wire black_white_bool, // 1 if you want an all black or all white thing
    #     input wire black_or_white, // 0 for all black and 1 for all white
    #     input wire valid_in,
    #     output logic valid_out,
    #     output logic [7:0] red,
    #     output logic [7:0] green, 
    #     output logic [7:0] blue
    # );
    
    dut.valid_in.value = 0 

    black_white_bool_inputs = [0, 0, 0, 1, 1]
    black_or_white_input = [0, 0, 0, 1, 0]

    inputs_hcount = [75, 461, 12, 0, 0]
    expected = [[0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 0], [0, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 1], [0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0], 
                [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]]
    outputs = [[], [], [], [], []]

    for i in range(len(inputs_hcount)):
        input_i_output_arr = []
        dut.h_count.value = inputs_hcount[i]
        dut.black_white_bool.value = black_white_bool_inputs[i]
        dut.black_or_white.value = black_or_white_input[i]
        dut.valid_in.value = 1
        await FallingEdge(dut.clk)
        
        for j in range(11):
            dut.graycode_index.value = j
            await FallingEdge(dut.clk)
            if dut.valid_out.value == 1:
                
                outputs[i].append(int(dut.red.value) // 255)
        dut.valid_in.value = 0

    for i in range(len(outputs)):
        for j in range(len(outputs[0])):
            assert outputs[i][j] == expected[i][11-j], "doesnt match"

    await ClockCycles(dut.clk, 5)
    assert dut.valid_out.value == 0

    await ClockCycles(dut.clk, 5)
    await FallingEdge(dut.clk)




if __name__ == "__main__":
    MODULE_NAME = "graycode_generator" # change this to the name of your module
    MODULE_DEPENDENCIES = []
    PARAMETERS = {}
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)