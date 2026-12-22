# Zebra: Striped-Light 3D Capture and Viewing 

## Abstract

We present **Zebra**, a dual-FPGA active-stereo scanner that
turns a commodity projector and hobbyist microcontroller
camera into a dense 3D-scanner with millimeter-scale depth
resolution. The system is comprised of two AMD Spartan-7
FPGAs, one responsible for structured light generation and
scanning (*capture*), and the other for depth calculation and
point cloud rendering (*display*). The capture FPGA projects 13
Gray code structured light sequences, columns of white and
black light encoding column identity information in binary,
and captures each frame with an OV5640 camera. This data
is then transmitted over SPI to the display FPGA, which uses
these column codes alongside camera calibration parameters
to calculate the depth at each pixel of the camera, which can
be rendered into a point cloud and displayed over HDMI.
Scanning a new scene takes about 6 seconds with a range
of 0.2 − 4 m. On a staircase at 0.3m we resolve steps down
to 1mm when averaged over a surface, with about 7mm of
noise per pixel

### Links
1. [Full Report](https://drive.google.com/file/d/17j-j6yj_B9TsDqchHdX4fDez4qgv0Wrq/view?usp=drive_link)
2. [Demo Video](https://drive.google.com/file/d/1cBou0qUa1sC26itn9zmDBhzJ1GoI9paT/view?usp=sharing)

<img width="3200" height="1976" alt="capture_fpga_block_downsampled" src="https://github.com/user-attachments/assets/528a6121-9f07-442a-ac89-d81374c45f1d" />

<img width="3200" height="1339" alt="display_block_downsampled" src="https://github.com/user-attachments/assets/d37ee9ee-dce1-49f6-8e85-3cd40e16785a" />

