import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge, FallingEdge, ReadOnly
from utils import test_start, runner

@cocotb.test()
async def first_test(dut):
    await test_start(dut)

    # careful about types (cocotb likes ints)
    
    dut.valid_in.value = 0 
    dut.data_in.value = 0

    inputs = [3, 1, 4, 1, 5, 9, 2, 6]
    expected = [3, 1, 4, 1, 5, 9, 2, 6]
    outputs = []

    for i in range(len(inputs)):
        dut.data_in.value = inputs[i]
        dut.valid_in.value = 1
        await FallingEdge(dut.clk)
        dut.valid_in.value = 0
        if dut.valid_out.value == 1:
            outputs.append(int(dut.data_out.value))

    await ClockCycles(dut.clk, 5)
    await FallingEdge(dut.clk)




if __name__ == "__main__":
    MODULE_NAME = "my_module" # change this to the name of your module
    MODULE_DEPENDENCIES = []
    PARAMETERS = {}
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)