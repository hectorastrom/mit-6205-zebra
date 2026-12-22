import serial
import numpy as np
from config import SERIAL_PORT_NAME, BAUD_RATE, camera_width, camera_height

def open_fpga():
    
    ser = serial.Serial(SERIAL_PORT_NAME,BAUD_RATE)
    print("Serial port initialized")

    return ser


# opens serial port, waits for 6 seconds of 8kHz audio data, writes it to output.wav

# set to proper serial port name and WAV!
# find the port name using test_ports.py

def grab(ser):
    ser.reset_input_buffer()
    ser.write(b"g")
    byte_count = camera_height * camera_width
    ypoints = []
    for i in range(byte_count):
        val = int.from_bytes(ser.read(),'little')
        # if ((i+1)%image_width==0):
        #     print(f"{(i+1)//image_width} rows complete")
        ypoints.append(val)

    assert len(ypoints) == 57600

    samples = bytearray(ypoints)

    samples_flat_array = np.frombuffer(samples, np.uint8)
    samples_shaped_array = samples_flat_array.reshape(camera_height, camera_width)

    return samples_shaped_array 

def close_fpga(ser):
    ser.close()

