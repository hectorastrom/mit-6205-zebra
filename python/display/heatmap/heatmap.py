"""
Heat-map viewer for code_bram.mem (180 x 320).
Words contain {code[8:0], valid}.

HDMI is RGB888, so we turn divide 9 bit code across two channels (red and blue):
  R8 = code[7:0]
  G8 = {0}
  B8 = {0, code[8], 6'b0}

Usage: python view_code_mem.py [code_bram.mem] [--save out.png]
"""

import argparse
from pathlib import Path
import numpy as np
import matplotlib.pyplot as plt

N_ROWS, N_COLS = 180, 320

ap = argparse.ArgumentParser()
ap.add_argument("path", nargs="?", default=str(Path(__file__).resolve().parent / "code_bram.mem"))
ap.add_argument("--save", default=None)
args = ap.parse_args()
path, save = args.path, args.save

# ---- load ------------------------------------------------------------------
with open(path) as f:
    word_Z = np.array([int(l, 16) for l in f if l.strip()], dtype=np.int64)

word_YX = word_Z.reshape(N_ROWS, N_COLS)
valid_YX = word_YX & 1
code_YX = word_YX >> 1

# ---- hardware-style colormap -----------------------------------------------
r8_YX = code_YX & 0xFF # 1111_1111 = 0xFF all 8 bottom bits
g8_YX = code_YX & 0x00 # constant 0
b8_YX = (code_YX >> 8 & 0x1) << 6 # MSB of code placed at bit 6 (0x40)

rgb_YXC = np.stack([r8_YX, g8_YX, b8_YX], axis=-1).astype(np.uint8)
rgb_YXC = np.einsum("yxc,yx->yxc", rgb_YXC, valid_YX.astype(np.uint8))

# ---- plot -------------------------------------------------------------------
fig, ax = plt.subplots(figsize=(10, 5.6))
ax.imshow(rgb_YXC, interpolation="nearest", aspect="equal")
ax.set_title(f"{path}: decoded projector columns")
ax.set_xlabel("camera x")
ax.set_ylabel("camera y")
fig.tight_layout()

if save:
    fig.savefig(save, dpi=150)
else:
    plt.show()
