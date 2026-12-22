"""
Generates a random set of N_POINTS on a unit-length sphere, scaling those values
to the complete integer range representatable by N_BITS
"""

import numpy as np
N_BITS = 8
N_POINTS = 100
FILENAME = f"POINT_CLOUD_{N_POINTS}_{N_BITS}b"
STORE_BINARY = True

# Generate a sphere
rng = np.random.default_rng(42)
points = rng.random((N_POINTS, 3))
norm = lambda x : np.sqrt(np.sum(x**2, axis=1))
points = points / norm(points).reshape(N_POINTS, 1) # normalize by euclidean norm
# print(norm(points)) # verify they all equal 1
# print(points)

# Quantize floating point to bit range (e.g. 0-255 for 8 bit)
max_val = 2**N_BITS - 1
quantized = points * max_val
quantized = quantized.astype(int)
# print(quantized)

def to_binary(x : int, bit_size = N_BITS):
    """bin() returns a string "0b1010" of the binary value, but we want the
    binary without the 0b prefix"""
    out = bin(x)[2:] 
    if bit_size is not None:
        n_bits = len(out)
        if n_bits < bit_size:
            # pad
            if n_bits < bit_size:
                out = f"{'0'*(bit_size-n_bits)}{out}"
        else: # >= bit_size
            # truncate
            out = out[:bit_size]
            
    return out

# Write values to plain text file
file_type = ".bin" if STORE_BINARY else ".txt"
with open(f"{FILENAME}{file_type}", "w") as f:
    if STORE_BINARY:
        # binary files have no lines, so: first 6 bits are bit xyz resolution (up to 63)
        # since we know each point is a 3 x NUM_BITS coordinate, we can count
        # the number of points as (total_bits_in_bin - 6) / 3 / NUM_BITS
        f.write(f"{to_binary(N_BITS & 0x3F, 6)}")
    else: 
        f.write(f"{N_BITS}\n")  # first line is metadata about bit size

    for i, (x, y, z) in enumerate(quantized):
        if STORE_BINARY:
            f.write(f"{to_binary(x)}{to_binary(y)}{to_binary(z)}")
        else:
            extension = "" if i == N_POINTS - 1 else "\n"
            f.write(f"{x},{y},{z}{extension}")

print(f"File saved as {FILENAME}{file_type}")

if STORE_BINARY:
    with open(f"{FILENAME}{file_type}", "r") as f:
        one_line = f.read()
        print(len(one_line))
        assert len(one_line) == 6 + N_BITS * 3 * N_POINTS, "too many bits written"
