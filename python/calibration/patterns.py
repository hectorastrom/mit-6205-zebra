import numpy as np
from config import proj_width, proj_height

def generate_gray_code(n): # generate 
    shifted_n = n >> 1
    gray_code_n = n ^ shifted_n
    return gray_code_n



def generate_3d_bit_plane_j(j, cols_or_rows, norm_inv): # different columns if cols_or_rows is 1

    # proj_width = 1280
    # proj_height

    frame_2d = np.full((proj_height, proj_width), -1.0)

    if (cols_or_rows):
        loop_size = proj_width
        line_size = proj_height

    else:
        loop_size = proj_height
        line_size = proj_width
        
    if (norm_inv): # norm_inv 1 when we want normal
        add = -1.0
        mult = 2.0
    else:
        add = 1.0
        mult = -2.0
   
    for i in range(loop_size):


        single_val = (((generate_gray_code(i) >> j) & 1) * mult) + add # make it so that a 0 bit becomes -1 and a 1 bit is 1
        row_or_col = np.full(line_size, single_val)

        if (cols_or_rows):
            frame_2d[:, i] = row_or_col
        else: 
            frame_2d[i] = row_or_col

    frame_rgb = np.stack([frame_2d] * 3, axis=-1)

    return frame_rgb
  
