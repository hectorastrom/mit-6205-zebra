

import cv2
import numpy as np
import matplotlib.pyplot as plt
from config import calib_grid_num_x_inner_corners, calib_grid_num_y_inner_corners

pattern_size = (calib_grid_num_x_inner_corners, calib_grid_num_y_inner_corners)


def show_corners(gray, corners):
    img = cv2.cvtColor(gray, cv2.COLOR_GRAY2RGB)
    cv2.drawChessboardCorners(img, pattern_size, corners.reshape(-1, 1, 2).astype(np.float32), True)

    plt.figure()
    plt.imshow(img)
    for k in range(len(corners)):
        plt.text(corners[k][0] + 3, corners[k][1] - 3, str(k), color="yellow", fontsize=7)
    plt.title("first corner = 0")
    plt.show()