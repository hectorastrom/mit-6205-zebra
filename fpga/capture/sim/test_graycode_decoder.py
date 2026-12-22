import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge, FallingEdge, ReadOnly, Timer
from utils import test_start, runner

@cocotb.test()
async def first_test(dut):
    # await test_start(dut)

    # careful about types (cocotb likes ints)
    
#     input wire clk,
#     input wire rst,
#     input wire [3:0] graycode_index,
#     input wire value_in; // 1 for white
#     input wire valid_in,
#     output logic valid_out,
#     output logic [10:0] gray_out,



    input_bits = [[0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 0], [0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 1], [0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0], 
        [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1], [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]] # these are the graycode values
    input_ints = [110, 299, 10, 2047, 0]
    expected = [75, 461, 12, 1365, 0]
    outputs = []

    for i in range(len(input_ints)):

        

        for j in range(11): #have to give it enough cycles to go through all the bits in the binary rep of the inputs
            dut.graycode_index.value = 10 - j

            dut.value_in.value = input_bits[i][j]
            dut.gray.value = int(input_ints[i])
            await Timer(8, "ns")
            input_ints[i] = int(dut.gray_out.value)

        outputs.append(int(dut.gray_out.value))


    print(outputs)
    for x in range(len(expected)):
        assert expected[x] == outputs[x], "you stink"

    
   




if __name__ == "__main__":
    MODULE_NAME = "graycode_decoder" # change this to the name of your module
    MODULE_DEPENDENCIES = []
    PARAMETERS = {}
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)