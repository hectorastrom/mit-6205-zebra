import numpy as np
from config import proj_width, proj_height, num_bits_col, num_bits_row, hold_frames, fpga_or_webcam
from patterns import generate_3d_bit_plane_j
from projector import show_image
import camera 
import grab_fpga

def solid(value):
    return np.full((proj_height, proj_width, 3), value, dtype=np.float32)

def show_grab(rgb_3d_array, hold_frames, win, pattern_stim, cam_handle):
# def show_image(rgb_3d_array, frames, win, pattern_stim):
    show_image(rgb_3d_array, hold_frames, win, pattern_stim)
    
    if fpga_or_webcam:
        return grab_fpga.grab(cam_handle)
    else:
        return camera.grab(cam_handle)

def cap_dir_seq(win, stim, cam_handle, direction): #direction is 1 for col

    if (direction):
        loop_size = num_bits_col
    else: 
        loop_size = num_bits_row

    white_grab = show_grab(solid(1.0), hold_frames, win, stim, cam_handle)
    black_grab = show_grab(solid(-1.0), hold_frames, win, stim, cam_handle)

    pos_grab = []
    neg_grab = []

    for j in range(loop_size):

# def generate_3d_bit_plane_j(j, cols_or_rows, norm_inv): # different columns if cols_or_rows is 1

        norm_bit_plane_j = generate_3d_bit_plane_j(j, direction, 1) # 1 for normal
        inv_bit_plane_j = generate_3d_bit_plane_j(j, direction, 0)

        norm_grab = show_grab(norm_bit_plane_j, hold_frames, win, stim, cam_handle)
        inv_grab = show_grab(inv_bit_plane_j, hold_frames, win, stim, cam_handle)

        pos_grab.append(norm_grab)
        neg_grab.append(inv_grab)

    return {
        "pos": np.stack(pos_grab),
        "neg": np.stack(neg_grab),
        "white": white_grab, 
        "black": black_grab,
        "direction": direction,
        "nbits": loop_size
    }

def save_capture(path, col_data, row_data=None):
    out = {
        "col_pos": col_data["pos"],
        "col_neg": col_data["neg"],
        "white": col_data["white"],
        "black": col_data["black"],
        "proj_width": proj_width,
        "proj_height": proj_height,
    }
    if row_data is not None:
        out["row_pos"] = row_data["pos"]
        out["row_neg"] = row_data["neg"]
    np.savez_compressed(path, **out)
