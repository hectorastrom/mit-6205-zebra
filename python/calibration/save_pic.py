import numpy as np
import cv2
import time
from grab_fpga import open_fpga, grab
from config import test_photo_dir
import os



# opens serial port, waits for 6 seconds of 8kHz audio data, writes it to output.wav

# set to proper serial port name and WAV!
# find the port name using test_ports.py
# CHANGE ME
SERIAL_PORT_NAME = "/dev/ttyUSB1"
BAUD_RATE = 115200

image_width = 320
image_height = 180
byte_count = image_height * image_width

ser = open_fpga()
print("Serial port initialized")

while True:

    ser.reset_input_buffer()
    print(" press enter with no text for a caputre")

    if input():
        break

    ser.write(b"g")
    
    
    ypoints = []
    for i in range(byte_count):
        val = int.from_bytes(ser.read(),'little')
        # if ((i+1)%image_width==0):
        #     print(f"{(i+1)//image_width} rows complete")
        ypoints.append(val)

    samples = bytearray(ypoints)

    samples_flat_array = np.frombuffer(samples, np.uint8)
    samples_shaped_array = samples_flat_array.reshape(image_height, image_width)

    timestamp = time.strftime("%Y%m%d-%H%M%S")


    print(cv2.imwrite(os.path.join(test_photo_dir, f"test_photo_{timestamp}.png"), samples_shaped_array))