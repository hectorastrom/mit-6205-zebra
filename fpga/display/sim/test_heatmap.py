import cocotb
import os
import random
import sys
from math import log
import logging
from pathlib import Path
from cocotb.clock import Clock
from cocotb.triggers import Timer, ClockCycles, RisingEdge, FallingEdge, ReadOnly, with_timeout
from cocotb.utils import get_sim_time as gst
from cocotb_tools.runner import get_runner
from utils import test_start, runner

MODULE_NAME = "heatmap"
MODULE_DEPENDENCIES = [] # list of filenames this relies on e.g. "pipeline.sv"
DOWNSAMPLE_HALVING_STEPS = 2
WORD_WIDTH = 10
WORD_ADDR_WIDTH = 16 # log_2(320 * 180 = 57600)
PARAMETERS = {
    "DOWNSAMPLE_HALVING_STEPS": DOWNSAMPLE_HALVING_STEPS,
    "WORD_WIDTH": WORD_WIDTH,
    "WORD_ADDR_WIDTH": WORD_ADDR_WIDTH,
}  # dict of "param" : value for module initialization

V_COUNT_MAX = 720
H_COUNT_MAX = 1280


@cocotb.test()
async def test_addr(dut):
    dut._log.info("Testing address mapping")
    await test_start(dut, clk=dut.pixel_clk)

    seen_addr = set()
    for v_count in range(V_COUNT_MAX):
        for h_count in range(H_COUNT_MAX):
            await RisingEdge(dut.pixel_clk)
            dut.h_count.value = h_count
            dut.v_count.value = v_count
            
            await ReadOnly()
            # tests in increasing precision
            # dut._log.info(dut.word_addr.value)
            assert int(dut.word_addr.value) < (180 * 320), f"word_addr exceeds size of 57,600 addr BRAM at {v_count=}, {h_count=}"
            seen_addr.add(int(dut.word_addr.value))
            
            div = 2 ** DOWNSAMPLE_HALVING_STEPS
            assert dut.word_addr.value == int(320 * (v_count // div) + h_count // div), "address downsampling mismatch"
            
            await FallingEdge(dut.pixel_clk)

    assert sorted(list(seen_addr)) == list(range(57600)), "some of 57,600 total addresses were not read from"

@cocotb.test()
async def test_code_to_pixel_conversion(dut):
    await test_start(dut, clk=dut.pixel_clk)

    # Load in the test data file (should be display/data/"code_bram.mem")
    bram_path = Path(__file__).resolve().parent.parent / "data" / "code_bram.mem"
    with open(bram_path, "r") as f:
        words = [int(l, 16) for l in f if l.strip()]
    assert all(w < (1 << WORD_WIDTH) for w in words) # ensure each word is WORD_WIDTH

    for v_count in range(V_COUNT_MAX):
        for h_count in range(H_COUNT_MAX):
            div = 2 ** DOWNSAMPLE_HALVING_STEPS
            idx = int(320 * (v_count // div) + h_count // div)
            word = words[idx]
            dut.word.value = int(word) # mock read from BRAM
            await RisingEdge(dut.pixel_clk)
            await ReadOnly()

            valid = word & 1
            code = word >> 1

            # These match heatmap.py mappings. We can modify these if we ever
            # extend beyond 9 bit codes
            red = code & 0xFF if valid else 0x00
            green = code & 0x00 
            blue = (code >> 8 & 0x1) << 6 if valid else 0x00

            assert dut.pixel_red.value == red, f"Red pixel mismatch at {v_count=}, {h_count=}, {idx=}"
            assert dut.pixel_green.value == green, f"green pixel mismatch at {v_count=}, {h_count=}, {idx=}"
            assert dut.pixel_blue.value == blue, f"blue pixel mismatch at {v_count=}, {h_count=}, {idx=}"

            await FallingEdge(dut.pixel_clk)


if __name__ == "__main__":
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)
