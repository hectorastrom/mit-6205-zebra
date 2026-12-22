import os
import sys
import time
from projector import open_projector, close_projector
from camera import open_camera, close_camera
from grab_fpga import open_fpga, close_fpga
from capture import cap_dir_seq, save_capture
from config import scan_dir, calib_pose_dir, fpga_or_webcam, capture_name_format


def run_capture(row_bool):
    os.makedirs(calib_pose_dir if row_bool else scan_dir, exist_ok=True)
    path = os.path.join(calib_pose_dir if row_bool else scan_dir, time.strftime(capture_name_format))


    cap = open_camera() if not fpga_or_webcam else open_fpga()
    win, stim = open_projector()

    try:
        row = None

        col = cap_dir_seq(win, stim, cap, 1)
        if row_bool:
            row = cap_dir_seq(win, stim, cap, 0) 
    finally:

        close_projector(win)
        if fpga_or_webcam:
            close_fpga(cap)
        else:
            close_camera(cap)

    save_capture(path, col, row)
    print(f"saved {path}")

if __name__ == "__main__":
    run_capture("--rows" in sys.argv)