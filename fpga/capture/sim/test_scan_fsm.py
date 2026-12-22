import cocotb
import numpy as np
from cocotb.triggers import ClockCycles, RisingEdge, FallingEdge, ReadOnly
from utils import test_start, runner

@cocotb.test()
async def first_test(dut):
    await test_start(dut)

    dut.start.value = 1
    await FallingEdge(dut.clk)
    dut.start.value = 0

    en_seq = []
    phase_seq = []
    bit_idx = []

    done = 0
    prev_en = 0
    en_len = 0

    for i in range(50):
        for j in range(20):
            if j == 0:
                dut.frame_edge.value = 1
            else:
                dut.frame_edge.value = 0
            await FallingEdge(dut.clk)
            en = int(dut.en.value)
            if en == 1 and prev_en == 0:
                phase_seq.append(int(dut.phase.value))
                bit_idx.append(int(dut.bit_idx.value))
            if en == 1:
                en_len += 1
            if en == 0 and prev_en == 1:
                en_seq.append(en_len)
                en_len = 0
            if int(dut.done.value) == 1:
                done += 1
            prev_en = en

    print("en windows")
    print(len(en_seq))
    print("en lengths")
    print(en_seq)
    print("phase")
    print(phase_seq)
    print("bit_idx")
    print(bit_idx)
    print("done pulses")
    print(done)

        


if __name__ == "__main__":
    MODULE_NAME = "scan_fsm" # change this to the name of your module
    MODULE_DEPENDENCIES = ["evt_counter.sv"]
    PARAMETERS = {"N": 2}
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)