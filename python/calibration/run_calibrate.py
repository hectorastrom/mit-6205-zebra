from corners import find_corners
from procam import decode_coarse, projector_corners, calibrate_projector, stereo_pose
from config import inner_corner_coordinates, proj_width, proj_height, decode_k, valid_thresh, corner_window_h, calib_pose_dir, calib_output_path
import numpy as np 
import glob
import os

M = np.column_stack((inner_corner_coordinates, np.zeros(len(inner_corner_coordinates))))
files = sorted(glob.glob(os.path.join(calib_pose_dir, "*.npz")))

cam_obs = []
proj_obs = []

for path in files:
    data = np.load(path)
    corners = find_corners(data["white"]) # have to flip it because the camera is picking things up backwards
    if corners is None:
        print("skipping this")
        print(path)
        continue
    up, valid_u = decode_coarse(data["col_pos"], data["col_neg"], proj_width, decode_k, valid_thresh)
    vp, valid_v = decode_coarse(data["row_pos"], data["row_neg"], proj_height, decode_k, valid_thresh)

    q = projector_corners(corners, up, vp, valid_u & valid_v, corner_window_h)

    if q is None:
        print("skipping this")
        print(path)

        continue

    cam_obs.append(corners)
    proj_obs.append(q)

print(len(cam_obs))

Kc, dist_c, Rs_c, ts_c = calibrate_projector(M, cam_obs) # at some point should rename this function to just calibrate

Kp, dist_p, Rs_p, ts_p = calibrate_projector(M, proj_obs)

R, t = stereo_pose(Rs_c, ts_c, Rs_p, ts_p)

print(np.linalg.norm(t)) # this should be the distance between the two apertures

np.savez(os.path.join(calib_output_path), Kc = Kc, dist_c = dist_c, Kp = Kp, dist_p = dist_p, R = R, t = t)


