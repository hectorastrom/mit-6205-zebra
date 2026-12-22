import numpy as np


pos_inf = float('inf')

def decode_gray_code(g):
    n = g
    s = g >> 1
    while np.any(s):
        n = n ^ s
        s = s >> 1
    return n

def arr_to_int(arr):
    result = 0 
    for bit in arr:
        result = (result << 1) | bit

    return result

def decode_stack(pos_stack, neg_stack, n_proj, valid_thresh):

    stack_width = pos_stack.shape[2]
    stack_height = pos_stack.shape[1]
    stack_depth = pos_stack.shape[0]
    
    up_3d = np.full((stack_depth, stack_height, stack_width), 0)
    min_contrast = np.full((stack_height, stack_width), pos_inf)

    for j in range(stack_depth):
        for row in range(stack_height):
            for col in range(stack_width):
                pos_color = pos_stack[j, row, col]
                neg_color = neg_stack[j, row, col]

                abs_contrast = abs(pos_color - neg_color)
                
                if pos_color > neg_color:
                    up_3d[j, row, col] = 1

                if abs_contrast < min_contrast[row, col]:
                    min_contrast[row, col] = abs_contrast



    up = np.full((stack_height, stack_width), -1)
    valid = np.full((stack_height, stack_width), False)

    for row in range(stack_height):
        for col in range(stack_width):

            depth_array_to_int = arr_to_int(up_3d[::-1, row, col])

            up[row, col] = decode_gray_code(depth_array_to_int)
            single_up = up[row, col]
            if ((min_contrast[row, col] > valid_thresh) & (single_up < n_proj)):
                valid[row, col] = True



    out = {
        "up": up,
        "contrast": min_contrast,
        "valid": valid
    }

    return out