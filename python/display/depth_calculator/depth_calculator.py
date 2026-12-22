"""
Python mock module for depth_calculator on FPGA.

Turns a 9 bit column code -> depth in space using known parameters of camera, projector,
and distance between them.

Camera is a distance B to right of projector.
Call camera origin, +X = right, so projector at X = -B

We mock an FPGA-suitable algorithm for computing depth as follows:
    x, y = camera pixel (320x180), c9 = 9-bit projector code (col >> 2)
    Z_mm = floor( (N0 + N1*c9) / (A - B*c9) )
    A = ax*x + ay*y + a0,   B = bx*x + by*y + b0
"""

import numpy as np
from pathlib import Path

STEPS = 12 # max distance we want to scan in mm (2**12 = 4096mm = 4m) 
Z_MIN = 200 # 200mm = 20cm. Min distance away for projector light to reflect to camera. 

def restoring_divider(n, m, steps=STEPS):
    """
    Runs a restoring divider to obtain floor(n / m) in a fixed number of steps,
    set by the maximimum bit resolution of the output Z. 
    """
    r = n # remainder
    q = 0 # quotient
    for i in reversed(range(steps)):
        subtract = 2 ** i * m
        if r < subtract:
            continue
        else:
            q += 2**i
            r -= subtract
    return q


NUM_ROWS = 180
NUM_COLS = 320


def load_consts():
    """Integer calibration constants (ax, ay, a0), (bx, by, b0), (N0, N1) to python ints."""
    script_dir = Path(__file__).resolve().parent
    calibration_consts = (
        script_dir.parents[1]
        / "calibration_outputs"
        / "rescaled_npz"
        / "depth_calc_constants.npz"
    )
    data = np.load(calibration_consts)
    ax, ay, a0 = (int(v) for v in data["A"])
    bx, by, b0 = (int(v) for v in data["B"])
    N0, N1 = (int(v) for v in data["N"])
    return ax, ay, a0, bx, by, b0, N0, N1


def load_code_mem(path=None):
    """code_bram.mem -> (c9_YX, valid_YX). Word format is {code[8:0], valid}."""
    if path is None:
        path = Path(__file__).resolve().parent.parent / "heatmap" / "code_bram.mem"
    with open(path) as f:
        word_Z = np.array([int(l, 16) for l in f if l.strip()], dtype=np.int64)
    word_YX = word_Z.reshape(NUM_ROWS, NUM_COLS)
    return word_YX >> 1, word_YX & 1


def compute_depth_map(c9_YX, valid_YX):
    ax, ay, a0, bx, by, b0, N0, N1 = load_consts()
    Z_YX = np.zeros((NUM_ROWS, NUM_COLS), dtype=np.uint16)
    for y in range(NUM_ROWS):
        A = a0 + y * ay
        B = b0 + y * by
        for x in range(NUM_COLS):
            c9 = int(c9_YX[y, x])  # column 9 bits
            valid = valid_YX[y, x]
            n = N0 + N1 * c9
            m = A - B * c9

            A += ax
            B += bx

            # start STEPS cycle division
            if not valid or m <= 0 or n >= (1 << STEPS) * m:
                continue                      # Z stays 0
            # q is at most 12 bits since we reject n > (m << 12) and compute n/m
            q = restoring_divider(n, m)
            Z_YX[y, x] = q if q >= Z_MIN else 0
        
    Z_valid_YX = Z_YX != 0 # in python mock we use Z=0 as indication of invalid
    return Z_YX, Z_valid_YX


def main():
    c9_YX, valid_YX = load_code_mem()
    print(c9_YX.max())
    Z_YX, _ = compute_depth_map(c9_YX, valid_YX)
    print(Z_YX)
    print(f"{np.count_nonzero(Z_YX) / np.size(Z_YX):.2f} nonzero")


if __name__ == "__main__":
    main()
