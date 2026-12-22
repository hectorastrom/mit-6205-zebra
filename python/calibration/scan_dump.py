import numpy as np
import time
from grab_fpga import open_fpga
from config import camera_width
from config import camera_height

ser = open_fpga()
ser.reset_input_buffer()
input("press enter, then btn[1] on the board")
raw = ser.read(2 * camera_width * camera_height)
ser.close()

b = np.frombuffer(raw, np.uint8).astype(int)
word = b[0::2] * 256 + b[1::2]
code = (word >> 1).reshape(camera_height, camera_width)
valid = (word & 1).reshape(camera_height, camera_width)

name = "../calibration_outputs/dumps/dump_" + time.strftime("%Y%m%d-%H%M%S")
np.savez(name + ".npz", code=code, valid=valid)
np.savetxt(name + ".mem", word, fmt="%03x")