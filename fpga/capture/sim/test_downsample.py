import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge, FallingEdge, ReadOnly
from utils import test_start, runner
import random




def create_orig_array():
    arr = np.zeros((720, 1280))

    for i in range(720):
        for j in range(1280):
            arr[i][j] = random.randint(0, 255)

    raveled_arr = arr.ravel()

    return arr, raveled_arr

def python_downsample(arr):
    downsampled_arr = np.zeros((180, 320))

    for i in range(180):
        for j in range(320):
            box_sum = 0
            for x in range(4):
                for y in range(4):
                    box_sum += arr[4*i + x][4*j + y]
            downsampled_arr[i][j] = (int(box_sum) >> 4)

    downsampled_arr_ravel = downsampled_arr.ravel()

    return downsampled_arr_ravel

# module downsample (

#     input wire clk,
#     input wire rst, 
#     input wire valid_in,
#     input wire [10:0] h_in,
#     input wire [9:0] v_in,
#     input wire [7:0] gray_in,
#     output logic valid_out,
#     output logic [8:0] h_out,
#     output logic [7:0] v_out,
#     output logic [7:0] gray_out

#     );

@cocotb.test()
async def first_test(dut):
    await test_start(dut)

    dut.valid_in.value = 0
    dut.gray_in.value = 0

    orig_arr, raveled_orig_arr = create_orig_array()

    python_downsampled_arr = python_downsample(orig_arr)

    
    outputs = np.zeros(320*180)

    for i in range(len(raveled_orig_arr)):
        dut.gray_in.value = int(raveled_orig_arr[i])
        dut.h_in.value = (i % 1280)
        dut.v_in.value = (i // 1280)
        
        dut.valid_in.value = 1
        await FallingEdge(dut.clk)
        dut.valid_in.value = 0
        if dut.valid_out.value == 1:
            h_out = int(dut.h_out.value)
            v_out = int(dut.v_out.value)
            outputs[320 * v_out + h_out] = int(dut.gray_out.value)
        await FallingEdge(dut.clk)
        if dut.valid_out.value == 1:
            h_out = int(dut.h_out.value)
            v_out = int(dut.v_out.value)
            outputs[320 * v_out + h_out] = int(dut.gray_out.value)


    await ClockCycles(dut.clk, 5)
    await FallingEdge(dut.clk)

    
    incorrect_count = 0

    for j in range(320*180):
        if outputs[j] != python_downsampled_arr[j]:
            print("found")
            incorrect_count += 1


    print("incorrect count:")
    print(incorrect_count)



if __name__ == "__main__":
    MODULE_NAME = "downsample"
    MODULE_DEPENDENCIES = []
    PARAMETERS = {}
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)