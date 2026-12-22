from math import ceil
from decode import decode_stack
import numpy as np
from homography import homography, apply_homography
from zhang import intrinsics, extrinsics
from refine import refine_camera

def decode_coarse(pos_stack, neg_stack, n_proj, k, valid_thresh):

    pos_stack = pos_stack.astype(np.int16)

    neg_stack = neg_stack.astype(np.int16)



    red_pos_stack = pos_stack[k:]
    red_neg_stack = neg_stack[k:]

    out = decode_stack(red_pos_stack, red_neg_stack, ceil(n_proj / 2 ** k), valid_thresh)
    # returns up, contrast, valid as a dictionary

    m = out["up"]
    u = m * 2**k + (2**k - 1)/2

    return u, out["valid"]


def projector_corners(cam_corners, up, vp, valid, h):

    side = 2*h + 1
    height, width = valid.shape
    q = []

    for i in range(len(cam_corners)):
        (mx, my) = cam_corners[i]
        cx = int(round(mx))
        cy = int(round(my))
        pixels = []
        dst = []
        for j in range(side ** 2):

            x = cx - h + j % side
            y = cy - h + j // side

            if 0 <= x < width and 0 <= y < height and valid[y, x]:
                pixels.append((x, y))
                dst.append((up[y, x], vp[y, x]))

        if len(pixels) < 20:
            return None

        Hij = homography(pixels, dst)
        qij = apply_homography(Hij, cam_corners[i:i+1])[0]
        q.append(qij)

    return np.array(q)

def calibrate_projector(M, proj_obs_list):

    H = []
    M2D = M[:,0:2]
    loop_range = len(proj_obs_list)

    for i in range(loop_range):
        qi = proj_obs_list[i]
        H.append(homography(M2D, qi))

    Kp0 = intrinsics(H)
    Rs0 = []
    ts0 = []

    for j in range(loop_range):
        R, t = extrinsics(Kp0, H[j])
        Rs0.append(R)
        ts0.append(t)

    Kp, distp, Rpi, tpi = refine_camera(Kp0, Rs0, ts0, M, proj_obs_list)
    return Kp, distp, Rpi, tpi

def stereo_pose(Rs_c, ts_c, Rs_p, ts_p):
    n = len(Rs_c)
    R_sum = np.zeros((3, 3))
    t_sum = np.zeros(3)

    for i in range(n):
        R_i = Rs_p[i] @ Rs_c[i].T
        t_i = ts_p[i] - R_i @ ts_c[i]
        R_sum = R_sum + R_i
        t_sum = t_sum + t_i

    R_bar = R_sum / n
    t = t_sum / n
    
    U, S, Wt = np.linalg.svd(R_bar)

    R = U @ np.diag([1, 1, np.linalg.det(U @ Wt)]) @ Wt

    return R, t


