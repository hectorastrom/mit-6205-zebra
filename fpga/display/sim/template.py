"""
Use as template for test bench files. Duplicate this then write
"""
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

MODULE_NAME = "TODO:"
MODULE_DEPENDENCIES = []  # list of filenames this relies on e.g. "pipeline.sv"
PARAMETERS = {
}  # dict of "param" : value for module initialization

random.seed(42)

@cocotb.test()
async def test_one(dut):
    await test_start(dut)


if __name__ == "__main__":
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)
