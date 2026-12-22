import numpy as np
import cv2
from config import calib_grid_num_x_inner_corners, calib_grid_num_y_inner_corners, window_tuple

pattern_size = (calib_grid_num_x_inner_corners, calib_grid_num_y_inner_corners)


def to_gray_uint8(frame):
    if frame.ndim == 3:
        frame = cv2.cvtColor(frame, cv2.COLOR_BGR2GRAY)
    return np.clip(frame, 0, 255).astype(np.uint8)


def find_corners(gray):
    flags = cv2.CALIB_CB_ADAPTIVE_THRESH + cv2.CALIB_CB_NORMALIZE_IMAGE
    ok, corners = cv2.findChessboardCorners(gray, pattern_size, flags=flags)

    if not ok:
        return None

    criteria = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 30, 0.01)
    corners = cv2.cornerSubPix(gray, corners, window_tuple, (-1, -1), criteria)

    return corners.reshape(-1, 2)
