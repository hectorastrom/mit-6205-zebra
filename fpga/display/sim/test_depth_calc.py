import cocotb
import os
import random
import re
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
# python model lives outside the fpga tree, so add it to sys.path
# (relative imports don't work when we run from sim/)
REPO_ROOT = Path(__file__).resolve().parents[3]
sys.path.append(str(REPO_ROOT / "python" / "display" / "depth_calculator"))
from depth_calculator import load_consts, load_code_mem, compute_depth_map
import numpy as np

MODULE_NAME = "depth_calculator"
MODULE_DEPENDENCIES = [
    "depth_consts.svh", 
    "divider.sv",
]  # list of filenames this relies on e.g. "pipeline.sv"
Z_BITS = 12
# divider latency is its WIDTH = max(N_W, M_U_W) imported from depth_consts
_svh = (Path(__file__).resolve().parent.parent / "hdl" / "depth_consts.svh").read_text()
find_width = lambda name: int(re.search(rf"localparam int {name}\s*=\s*(\d+)", _svh).group(1))

# +1 because we drive and sample on the same rising edge, so we see the output
# from the previous edge's state
PRE_DIV_STAGES = 4 # pipeline stages computing n, m before the divider
OVERALL_DELAY = PRE_DIV_STAGES + max(find_width("N_W"), find_width("M_U_W")) + 1
PARAMETERS = {
    "Z_BITS": Z_BITS,
    "Z_MIN": 200,
}  # dict of "param" : value for module initialization

random.seed(42)

ax, ay, a0, bx, by, b0, N0, N1 = load_consts()
# we'll compare to Z_YX all at once at the end
codes_YX, valids_YX = load_code_mem()
Z_YX, Z_valid_YX = compute_depth_map(codes_YX, valids_YX)

print("\n"*3 + "-"*50)
print("Stats about Z from THIS code_bram.mem:")
print(f"Total points = {Z_YX.size}; nonzero (valid and >{200})= {np.count_nonzero(Z_YX)}")
print(f"Mean: {Z_YX.mean():.1f}, mean nonzero: {Z_YX[Z_YX != 0].mean():.1f}, max: {Z_YX.max()}, min: {Z_YX.min()}")
print(f"Num valid points = {np.count_nonzero(valids_YX)}")
print("-" * 50 + "\n" * 3 )


@cocotb.test()
async def test_one(dut):
    await test_start(dut)

    coords = [(y, x) for y in range(180) for x in range(320)]
    n_checked = 0
    n_valid = 0
    # Run len(coords) + OVERALL_DELAY cycles so the extra cycles drain the pipeline.
    # The last OVERALL_DELAY inputs get checked too (inputs are held at the
    # last pixel during the drain) but outputs for them are ignored.
    for i in range(len(coords) + OVERALL_DELAY):
        y, x = coords[min(i, len(coords) - 1)] # don't advance past len(coords)
        dut.code_y.value = y
        dut.code_x.value = x
        dut.code.value = int(codes_YX[y, x])
        dut.code_valid.value = int(valids_YX[y, x])

        if i >= OVERALL_DELAY:
            # output now belongs to the pixel fed OVERALL_DELAY cycles ago
            ey, ex = coords[i - OVERALL_DELAY]
            ez = int(Z_YX[ey, ex])
            evalid = Z_valid_YX[ey, ex]
            assert dut.z_x.value == ex, f"Incorrect x at ({ey=}, {ex=})"
            assert dut.z_y.value == ey, f"Incorrect y at ({ey=}, {ex=})"
            # module returns 0 for rejected | < Z_MIN points
            assert dut.z_valid.value == evalid, f"Incorrect valid at ({ey=}, {ex=})"
            # z is garbage when invalid, so only compare it when valid
            if ez != 0:
                assert dut.z.value == ez, f"Incorrect Z at ({ey=}, {ex=}): got {dut.z.value.to_unsigned()}, want {ez}"
                n_valid += 1
            n_checked += 1

        await ClockCycles(dut.clk, 1)

    assert n_checked == len(coords), f"only checked {n_checked}/{len(coords)} pixels"
    dut._log.info(f"checked {n_checked} pixels, {n_valid} with valid z")


if __name__ == "__main__":
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)
