import cocotb
import os
import random
import sys
from math import log
import logging
from pathlib import Path
from cocotb.clock import Clock
from cocotb.triggers import (
    Timer,
    ClockCycles,
    RisingEdge,
    FallingEdge,
    ReadOnly,
    with_timeout,
)
from cocotb.utils import get_sim_time as gst
from cocotb_tools.runner import get_runner
from utils import test_start, runner

MODULE_NAME = "divider"
MODULE_DEPENDENCIES = []  # list of filenames this relies on e.g. "pipeline.sv"
WIDTH = 40
TAG_WIDTH = 18
PARAMETERS = {
    "WIDTH": WIDTH,
    "TAG_WIDTH": TAG_WIDTH
}  # dict of "param" : value for module initialization

random.seed(42)

# TIL: we can run a specific test with COCOTB_TEST_FILTER=test_delay_line python test_divider.py


async def feed_request(dut, N, M):
    """
    Set the dividend <= N, divisor <= M, and pulse data_valid_in for a cycle. 
    """
    dut.dividend_in.value = N
    dut.divisor_in.value = M
    dut.data_valid_in.value = 1
    await FallingEdge(dut.clk)
    dut.data_valid_in.value = 0


@cocotb.test()
async def test_divider_fixed_clean(dut):
    """
    Check correctness of divider's quotient on a small chosen input.
    """
    await test_start(dut)
    N = 10000
    M = 100
    await feed_request(dut, N, M)
    await ClockCycles(dut.clk, WIDTH)

    assert dut.data_valid_out.value == 1, f"Output not valid after {WIDTH} cycles"
    assert dut.quotient_out.value == N // M, f"Incorrect quotient {int(dut.quotient_out.value)}!={N//M}"
    assert dut.remainder_out.value == 0, f"Remainder {int(dut.remainder_out.value)} is nonzero"


@cocotb.test()
async def test_divider_fixed_remainder(dut):
    """
    Check correctness of divider's quotient AND remainder on a small chosen
    input. 
    """
    await test_start(dut)
    N = 10009
    M = 100
    Q = N // M
    R = N % M

    await feed_request(dut, N, M)
    await ClockCycles(dut.clk, WIDTH)

    assert dut.data_valid_out.value == 1, f"Output not valid after {WIDTH} cycles"
    assert dut.quotient_out.value == Q, f"Incorrect quotient {int(dut.quotient_out.value)}!={Q}"
    assert dut.remainder_out.value == R, f"Remainder {int(dut.remainder_out.value)} != {R}"


@cocotb.test()
async def test_divider_random_pausing(dut):
    """
    Test divider on 10 random inputs from 1->2^40, waiting for the result to
    pass fully through the divider stages before pushing a new one. Back-to-back
    pipelined test is the next one. 
    """
    await test_start(dut)
    # we set the seed to 42 at the top of the file
    for i in range(10):
        dut._log.info(f"Random pausing feed {i}")
        # divider is unsigned so min is 0
        random_dividend = random.randint(1, 2**WIDTH-1)
        random_divisor = random.randint(1, 2**WIDTH-1)
        Q = random_dividend // random_divisor
        R = random_dividend % random_divisor
        await feed_request(dut, random_dividend, random_divisor)
        await ClockCycles(dut.clk, WIDTH) # wait for result to pass fully thru pipeline

        assert dut.data_valid_out.value == 1, f"Output not valid after {WIDTH} cycles"
        assert dut.quotient_out.value == Q, f"Incorrect quotient {int(dut.quotient_out.value)}!={Q}"
        assert dut.remainder_out.value == R, f"Remainder {int(dut.remainder_out.value)} != {R}"
        await FallingEdge(dut.clk)


@cocotb.test()
async def test_divider_random_pipelined(dut):
    """
    Worst case for divider: feed WIDTH-1 back-to-back (0 cycles between) random
    inputs, and confirm they all come out correctly and in-order.
    """
    await test_start(dut)
    expectations = [] # (Q, R) in order of feed
    # Feed WIDTH-1 values
    for i in range(WIDTH-1):
        dut._log.info(f"Random pipelined feed {i}")
        # divider is unsigned so min is 0
        random_dividend = random.randint(1, 2**WIDTH - 1)
        random_divisor = random.randint(1, 2**WIDTH - 1)
        Q = random_dividend // random_divisor
        R = random_dividend % random_divisor
        expectations.append((Q, R))
        dut.dividend_in.value = random_dividend
        dut.divisor_in.value = random_divisor
        dut.data_valid_in.value = 1
        await FallingEdge(dut.clk)
    dut.data_valid_in.value = 0

    # Fed WIDTH-1 values, so first data_valid_out should be high NEXT cycle
    assert dut.data_valid_out.value == 0, "data_valid_out is high too EARLY"
    await ClockCycles(dut.clk, 1)

    for i in range(WIDTH-1):
        await RisingEdge(dut.clk)
        Q, R = expectations[i]
        assert dut.data_valid_out.value == 1, f"Output not valid when expected {i}"
        assert dut.quotient_out.value == Q, f"Incorrect quotient {int(dut.quotient_out.value)}!={Q}"
        assert dut.remainder_out.value == R, f"Remainder {int(dut.remainder_out.value)} != {R}"

    # data_out_valid should have dropped after processing all pipelined inputs
    await ClockCycles(dut.clk, 1)
    assert dut.data_valid_out.value == 0, "data_valid_out is high too LONG"

    await ClockCycles(dut.clk, 5)


@cocotb.test()
async def test_delay_line(dut):
    """
    Confirm that delay_line holds the right ordering of inputs and timing of
    outputs.
    """
    await test_start(dut)
    dut._log.info("\nStarting delay line test...")
    dut.data_valid_in.value = 1 # hold 1 till we feed all tags
    history = [] # keep history to fixed WIDTH
    for y in range(180):
        for x in range(320):
            # arbitrarily invalid from x in (0, 20)
            valid = not (x > 0 and x < 20)
            tag_input = (y << 10) | (x << 1) | int(valid)

            dut.tag_in.value = tag_input
            if len(history) == WIDTH + 1:
                expected = history.pop(0) # fed WIDTH ago
                assert dut.data_valid_out.value == 1, f"data_valid_out not high after {WIDTH} delay"
                assert dut.tag_out.value == expected, f"tag_out={dut.tag_out.value} does not match tag {expected} fed {WIDTH} cycles ago" 

            history.append(tag_input)
            await ClockCycles(dut.clk, 1)

    # Drain the last WIDTH+1 tags unchecked in history.
    while history:
        expected = history.pop(0)
        assert (
            dut.data_valid_out.value == 1
        ), f"data_valid_out not high after {WIDTH} delay"
        assert (
            dut.tag_out.value == expected
        ), f"tag_out={dut.tag_out.value} does not match tag {expected} fed {WIDTH} cycles ago"
        await ClockCycles(dut.clk, 1)


if __name__ == "__main__":
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)
