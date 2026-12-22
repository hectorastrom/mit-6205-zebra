import cocotb
import os
import sys
from pathlib import Path
from cocotb.clock import Clock
from cocotb.triggers import Timer, ClockCycles, RisingEdge, FallingEdge, ReadOnly, with_timeout
from cocotb_tools.runner import get_runner

async def test_start(dut, clk=None):
    """
    Start method used in every test
    1. Start 100MHz clock on dut.clk
    1. Reset module
    1. Unreset, then wait a cycle
    """
    clk = dut.clk if clk is None else clk # allow differently-named clock signals
    cocotb.start_soon(Clock(clk, 10, unit="ns").start()) # 100 MHz clk
    dut.rst.value = 1
    await ClockCycles(clk, 2)
    await FallingEdge(clk)
    dut.rst.value = 0
    await FallingEdge(clk)

def runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS):
    """
    Generic runner method.
    Update MODULE_NAME, MODULE_DEPENDENCIES, and PARAMETERS in main
    """
    hdl_toplevel_lang = os.getenv("HDL_TOPLEVEL_LANG", "verilog")
    sim = os.getenv("SIM", "icarus")
    proj_path = Path(__file__).resolve().parent.parent
    sys.path.append(str(proj_path / "sim" / "model"))
    sources = [proj_path / "hdl" / f"{MODULE_NAME}.sv"]
    # additional dependencies:
    for dep in MODULE_DEPENDENCIES:
        sources += [proj_path / "hdl" / dep]

    # -I lets modules `include .svh files in hdl/
    build_test_args = ["-Wall", "-I", str(proj_path / "hdl")]
    parameters = PARAMETERS
    hdl_toplevel = MODULE_NAME
    sys.path.append(str(proj_path / "sim"))
    runner = get_runner(sim)
    runner.build(
        sources=sources,
        hdl_toplevel=hdl_toplevel,
        always=True,
        build_args=build_test_args,
        parameters=parameters,
        timescale=("1ns", "1ps"),
        waves=True,
    )
    run_test_args = []
    # __file__ here is utils.py; we want the test file that called runner(),
    # i.e. the script being run as __main__
    test_file = Path(sys.modules["__main__"].__file__).stem
    runner.test(
        hdl_toplevel=hdl_toplevel,
        test_module=test_file,
        test_args=run_test_args,
        waves=True,
    )


if __name__ == "__main__":
    MODULE_NAME = "test_module"
    MODULE_DEPENDENCIES = [] # list of filenames this relies on e.g. "pipeline.sv"
    PARAMETERS = {
        } # dict of "param" : value for module initialization
    runner(MODULE_NAME, MODULE_DEPENDENCIES, PARAMETERS)
