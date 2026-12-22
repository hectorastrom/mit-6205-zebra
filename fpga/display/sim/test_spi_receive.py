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

MODULE_NAME = "spi_receiver"
MODULE_DEPENDENCIES = [] # list of filenames this relies on e.g. "pipeline.sv"
DATA_WIDTH = 10
DCLK_PERIOD = 16
PARAMETERS = {
        "DATA_WIDTH": DATA_WIDTH,
} # dict of "param" : value for module initialization


class fake_spi_con:
    """Mirrors spi_con's waveform: dclk idles low, cs drops together with the
    first copi bit, dclk rises mid-bit, and the falling edge (next copi bit /
    final cs rise) are all on the same clk edge."""
    def __init__(self, dut, dclk_cycle_length : int = DCLK_PERIOD):
        assert dclk_cycle_length >= 2 and dclk_cycle_length % 2 == 0
        self.dut = dut
        self.period = dclk_cycle_length  # in clk cycles
        # idle bus state
        dut.cs.value = 1
        dut.dclk.value = 0
        dut.copi.value = 0

    async def transmit(self, msg, nbits=DATA_WIDTH, verbose=False):
        half = self.period // 2
        await RisingEdge(self.dut.clk)
        self.dut.cs.value = 0
        for i in reversed(range(nbits)):
            bit = (msg >> i) & 1
            self.dut.copi.value = bit
            await ClockCycles(self.dut.clk, half)
            self.dut.dclk.value = 1
            if verbose:
                self.dut._log.info(f"Sending {bit} on COPI (rising dclk)")
            await ClockCycles(self.dut.clk, half)
            self.dut.dclk.value = 0
        self.dut.cs.value = 1


async def capture_valid(dut, max_cycles=500):
    """Background monitor: returns data_received on the clk edge data_valid
    (a 1-cycle pulse) goes high waiting as long as it takes (varies by period)."""
    for _ in range(max_cycles):
        await RisingEdge(dut.clk)
        await ReadOnly()  # sees post assignment <= values on this edge 
        if dut.data_valid.value == 1:
            return int(dut.data_received.value)
        await FallingEdge(dut.clk) # exit ReadOnly before waiting again
    raise AssertionError("data_valid never pulsed")


async def test_recieve_variable_clk(dut, period):
    dut._log.info(f"Starting receive test with {period=}...")
    spi_con = fake_spi_con(dut, period)  # 25 MHz dclk from 100 MHz clk
    await test_start(dut)
    await ClockCycles(dut.clk, 4)  # synchronizer settle
    msg = 0b10_1111_0011 # arbitrary 10 bit word
    # we have to start an asychronous monitor to watch for data_valid
    # because it'll flip in the middle of a period. In FPGA code this'll be a
    # constant always_ff monitor on data_valid that we then latch the output from
    monitor = cocotb.start_soon(capture_valid(dut))
    await spi_con.transmit(msg, 10, True)
    assert await monitor == msg

# Single message tests
@cocotb.test()
async def test_receive_6_25mhz(dut):
    await test_recieve_variable_clk(dut, 16)

    
@cocotb.test()
async def test_receive_12_5mhz(dut):
    await test_recieve_variable_clk(dut, 8)


@cocotb.test()
async def test_receive_25mhz(dut):
    await test_recieve_variable_clk(dut, 4)


@cocotb.test()
async def test_receive_50mhz(dut):
    await test_recieve_variable_clk(dut, 2)


async def bram_writer(dut, mem):
    """Models the sv always_ff loop we'd use: on every data_valid, write
    data_received to the next address in our code BRAM"""
    while True:
        await RisingEdge(dut.clk)
        await ReadOnly()
        if dut.data_valid.value == 1:
            mem.append(int(dut.data_received.value))
        await FallingEdge(dut.clk)


async def stream_random_words(dut, period, n_words):
    random.seed(6205)
    spi_con = fake_spi_con(dut, period)
    await test_start(dut)
    await ClockCycles(dut.clk, 4)  # synchronizer settle

    mem = []
    cocotb.start_soon(bram_writer(dut, mem))
    # choose random set of bits to send
    sent = [random.getrandbits(DATA_WIDTH) for _ in range(n_words)]
    for word in sent: # back to back sends, like spi_con with trigger held high
        await spi_con.transmit(word, DATA_WIDTH)
    await ClockCycles(dut.clk, 10)  # flush the last word through the sync

    assert len(mem) == len(sent), f"got {len(mem)} words, sent {len(sent)}"
    for i, (got, exp) in enumerate(zip(mem, sent)):
        assert got == exp, f"word {i}: got {got:#05x}, expected {exp:#05x}"


@cocotb.test()
async def test_stream_25mhz(dut):
    await stream_random_words(dut, 4, 320 * 180) # all pixels


@cocotb.test()
async def test_stream_50mhz(dut):
    await stream_random_words(dut, 2, 2000) # smaller test at higher rate


if __name__ == "__main__":
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)
