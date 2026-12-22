"""
Write synthetic, physically plausible decoded-code data to a .mem file, to be
loaded into code_bram on the display FPGA.

Scenario: a flat wall, parallel to the camera-projector baseline, far enough
away that the projected image fills only PROJECTED_IMG_SIZE of the camera
frame. Every projector column is visible, but there are fewer camera columns
than projector columns, so each camera pixel integrates ~1.33 projector columns.

Word format per pixel (row-major, 180 x 320): {code[CODE_BIT_COUNT-1:0], valid},
where code is the binary projector column index (Gray-decoded on the capture FPGA).
"""
import numpy as np
from pathlib import Path

CODE_BIT_COUNT = 9
N_ROWS, N_COLS = 180, 320
N_PROJ_COLS = 320
PROJECTED_IMG_SIZE = 0.9 # portion of camera frame occupied by projector img

# RNG for which project column gets sampled when multiple are bundled under a
# camera pixel
rng = np.random.default_rng(0)

# ----
# Everything is done with respect to PROJECTOR coordinates!
# ----

# Valid margins of projected image
valid_h = round(N_ROWS * PROJECTED_IMG_SIZE)
valid_w = round(N_COLS * PROJECTED_IMG_SIZE)
y0 = (N_ROWS - valid_h) // 2 # start row of projected image
x0 = (N_COLS - valid_w) // 2 # start col of projected image
scale = N_PROJ_COLS / valid_w

r_YX = rng.random((N_ROWS, N_COLS))  # one random number per pixel

code_YX = np.zeros((N_ROWS, N_COLS), dtype=np.int64)
valid_YX = np.zeros((N_ROWS, N_COLS), dtype=np.int64)

for y in range(N_ROWS):
    for x in range(N_COLS):
        inside_y = y0 <= y < y0 + valid_h
        inside_x = x0 <= x < x0 + valid_w
        if not (inside_y and inside_x):
            continue  # stays code 0, valid 0
        valid_YX[y, x] = 1

        # 1. which stretch of projector columns does camera pixel x see?
        camera_left = (x - x0) * scale      # left proj col for pixel x
        camera_right = camera_left + scale  # right proj col for pixel x

        # 2. fraction overlap with every projector column k, which occupies [k, k+1)
        overlap_K = []
        for k in range(N_PROJ_COLS):
            # by default a column is seen by a single pixel, but here we
            # possibly extend that 
            lo = max(camera_left, k)
            hi = min(camera_right, k + 1)
            overlap_K.append(max(0.0, hi - lo))

        # 3. turn overlaps into probabilities that sum to 1
        total = sum(overlap_K)
        weight_K = [o / total for o in overlap_K]

        # 4. roll a weighted die: walk along the columns, adding weights
        r = r_YX[y, x] # [0, 1)
        chosen = N_PROJ_COLS - 1  # fallback
        running = 0.0
        for k in range(N_PROJ_COLS):
            running += weight_K[k]
            if r < running:
                chosen = k
                break
        code_YX[y, x] = chosen


code_YX = np.where(valid_YX, code_YX, 0) # code_XY at valid, 0 at invalid
# word is the {code[8:0], valid} message
word_YX = (code_YX << 1) | valid_YX.astype(np.int64)

hex_count = int(np.ceil(CODE_BIT_COUNT / 4))
with open(Path(__file__).resolve().parent / "code_bram.mem", "w") as f:
    for w in word_YX.flatten(): 
        f.write(f"{w:0{hex_count}x}\n") # nested f string; limits hex char count

print(f"Memory wrote for {N_PROJ_COLS} col projector image onto a {N_ROWS} x {N_COLS} camera image taking up {PROJECTED_IMG_SIZE} of the frame")
