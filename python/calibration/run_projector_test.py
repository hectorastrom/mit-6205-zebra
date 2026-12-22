import numpy as np
from config import proj_width, proj_height, hold_frames
from projector import open_projector, show_image, close_projector

img = np.full((proj_height, proj_width, 3), -1.0)
img[:40, :, :] = 1.0

win, stim = open_projector()
show_image(img, hold_frames * 10, win, stim)
close_projector(win)