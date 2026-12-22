"""
Python model for pc_renderer module on FPGA.

Z (mm, from depth_calculator) --> frame_buffer inputs (180 x 320, 8 bit)

One pixel is output per cycle from this pipelined module.

We mock an FPGA-suitable algorithm for a single pixel as follows:
    0  scale      X_s = Z*(x_c-o_x), Y_s = Z*(y_c-o_y), Z_s = Z*f
                  Scaled coordinates are in mm*px.
    1  pivot      d_X = X_s-X_Ps, d_Z = Z_s-Z_Ps
    2  rotate     X_r = (d_X*C + d_Z*S) >>> 14
                  Z_r = ((d_Z*C - d_X*S) >>> 14) + rho_f
                  Y_r = Y_s
    3  highpass   valid = Z > 0 && Z_r >= Z_MIN_s
    4  divide     r = (f << 24) // Z_r (pipelined divider)
    5  project    u = ((X_r*r) >>> 24) + o_x, v = ((Y_r*r) >>> 24) + o_y
    6  write      we = valid && in-bounds
                  addr = (v << 8) + (v << 6) + u
                  l = min(255, r >> lum_shift)
"""

import sys
from pathlib import Path
import numpy as np

# fix imports so we can run as not a module
if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[3]))

from python.display.pc_renderer.render_consts import (
    gather_intrinsics,
    gen_yaw_bram,
    ROTATION_FRAC_BITS,
    PIVOT_MM,
    RHO_MM,
    NUM_ROWS,
    NUM_COLS,
    Z_MIN,
    R_SHIFT,
)
from python.display.depth_calculator.depth_calculator import load_code_mem, compute_depth_map

LUM_SHIFT = 8

f, o_x, o_y = gather_intrinsics(False)
Cs, Ss = gen_yaw_bram(False)
script_dir = Path(__file__).resolve().parent
test_path = (
    script_dir.parent
    / "tester"
    / "test_scan_11_05pm.mem"
)
Z_YX, Z_valid_YX = (x.tolist() for x in compute_depth_map(*load_code_mem(test_path)))

Z_MIN_s = Z_MIN * f


# Helpers to verify the bit lengths I intend to choose
def fits_unsigned(x, bits):
    """Checks if x is between 0 and 2**bits"""
    return 0 <= x < (1 << bits)


def fits_signed(x, bits):
    """Checks, if x is interpreted as signed, that it fits within a signed value
    of length bits"""
    return -(1 << (bits - 1)) <= x < (1 << (bits - 1))


def render_one_pixel(Z, x_c, y_c, C, S, X_Ps, Z_Ps, rho_f):
    # cycle = 0

    # 0. scale
    # x_c < 320, Z < 4096. log2(319 * 4095) = 21. to be safe signed we'll use 22
    X_s = Z * (x_c - o_x)
    # y_c < 180, Z < 4096. log2(179 * 4095) = 20. to be safe signed we'll use 21
    Y_s = Z * (y_c - o_y)
    # Z < 4096, f ~ 300. log2(4095 * 300) = 21
    Z_s = Z * f
    # only check widths for positive Z; garbage depths are masked out below
    if Z > 0:
        assert fits_signed(X_s, 22) and fits_signed(Y_s, 21) and fits_unsigned(Z_s, 21)

    # cycle = 1

    # 1. pivot coordinate adjustment
    d_X = X_s - X_Ps # possibly negative
    d_Z = Z_s - Z_Ps # possibly negative
    
    # gather C from BRAM...
    # cycle = 3

    # 2. rotate (>> here is SIGNED SHIFT >>>)
    # rotation matrix expanded product
    X_r = (d_X * C + d_Z * S) >> ROTATION_FRAC_BITS
    Z_r = ((d_Z * C - d_X * S) >> ROTATION_FRAC_BITS) + rho_f
    Y_r = Y_s

    # 3. proximity highpass removing points below Z_MINs or computed Z < 0
    valid = (Z > 0) and (Z_r >= Z_MIN_s)
    if not valid:
        return False, 0, 0, 0
    assert fits_unsigned(Z_r, 24)

    # cycle = 4

    # 4. divide to get r
    # f ~ 300, so numerator is 9 + R_SHIFT = 33 bits
    assert fits_unsigned(f << R_SHIFT, 9 + R_SHIFT)
    r = (f << R_SHIFT) // Z_r # pipelined divider in hardware
    assert fits_unsigned(r, R_SHIFT)

    # divider takes dividend # cycles = 33
    # cycle = 37

    # 5. pinhole projection to screen
    u = ((X_r * r) >> R_SHIFT) + o_x
    v = ((Y_r * r) >> R_SHIFT) + o_y

    # 6. luminosity calculation
    l = r >> LUM_SHIFT
    if l > 255:
        l = 255
    return valid, u, v, l

    # cycle = 38 (value to pipeline for = 1 + 2 + 1 + 1 + 9 + R_SHIFT)

def render_all(
    Z_YX=Z_YX, # from depth_calculator python, or one at a time from depth_calculator sv
    Z_valid_YX=Z_valid_YX, # validity mask matching Z_YX
    theta = 0, # 0 - 1023 span over all positions
    pivot_mm = PIVOT_MM, # (X_P, Z_P) in mm, point camera orbits; fixed in render_consts
    rho_mm = RHO_MM, # match to Z_P to avoid magnification
):
    X_P, Z_P = pivot_mm
    if Z_P != rho_mm:
        print("Z_P != rho will lead to magnification")

    X_Ps, Z_Ps, rho_f = (f * x for x in (X_P, Z_P, rho_mm))
    C, S = Cs[theta], Ss[theta]
    frame_buffer = [0] * (NUM_ROWS * NUM_COLS) # 1D 57600
    valid_YX = [[False] * NUM_COLS for _ in range(NUM_ROWS)] # 2D
    we_YX = [[False] * NUM_COLS for _ in range(NUM_ROWS)] # 2D
    u_YX = [[0] * NUM_COLS for _ in range(NUM_ROWS)]  # 2D
    v_YX = [[0] * NUM_COLS for _ in range(NUM_ROWS)]  # 2D

    for y_c in range(NUM_ROWS): 
        for x_c in range(NUM_COLS):
            pc_valid, u, v, l = render_one_pixel(
                Z_YX[y_c][x_c], x_c, y_c, C, S, X_Ps, Z_Ps, rho_f
            )
            # depth validity from depth_calculator & highpass validity from renderer
            valid = Z_valid_YX[y_c][x_c] and pc_valid
            valid_YX[y_c][x_c] = valid
            u_YX[y_c][x_c] = u
            v_YX[y_c][x_c] = v

            # can't write off screen, and never write invalid pixels
            # everything else is black from CLEAR state in render_fsm
            we = valid and 0 <= u < NUM_COLS and 0 <= v < NUM_ROWS
            we_YX[y_c][x_c] = we
            if we:
                addr = (
                    v * NUM_COLS + u
                )  # uses a multiplier; there are smarter ways to combine shifts without a multiplier
                # simplest to write last pixel as opposed to brightest (no read
                # request from BRAM), but leads to worse looking renders
                frame_buffer[addr] = l
                
    return dict(
        frame_buffer=frame_buffer,
        valid_YX=valid_YX,
        we_YX=we_YX,
        u_YX=u_YX,
        v_YX=v_YX
    )


if __name__ == "__main__":
    out = render_all()
    # print(out)
