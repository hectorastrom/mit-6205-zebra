import cv2
import numpy as np
from config import camera_height, camera_width, camera_index, camera_warmup_frames, camera_manual_exposure_value, camera_exposure, grab_flush_seconds
import time

def open_camera():

    cap = cv2.VideoCapture(camera_index, cv2.CAP_DSHOW)
    cap.set(cv2.CAP_PROP_FRAME_WIDTH, camera_width)
    cap.set(cv2.CAP_PROP_FRAME_HEIGHT, camera_height)
    for _ in range(camera_warmup_frames):
        cap.read()
    cap.set(cv2.CAP_PROP_AUTO_EXPOSURE, camera_manual_exposure_value)
    cap.set(cv2.CAP_PROP_EXPOSURE, camera_exposure)
    ok, frame = cap.read()
    assert ok, "camera returned no frame"
    assert frame.shape[:2] == (camera_height, camera_width), "camera size doesn't match what we expected in configu"
    return cap

def close_camera(cap):
    cap.release()

def grab(cap):
    t0 = time.perf_counter()
    while time.perf_counter() - t0 < grab_flush_seconds:
        cap.grab()
    ok, frame = cap.read()
    assert ok, "camera read failed"
    return cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY).astype(np.float32)
