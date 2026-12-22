import numpy as np
import glob
import os
from procam import decode_coarse
from triangulate import pixel_rays, pixel_coeffs, depth_map, point_cloud
from config import proj_width, camera_width, camera_height, decode_k, valid_thresh, z_min, z_max, scan_dir, calib_output_path

calib = np.load(calib_output_path)
Kc = calib["Kc"]
dist_c = calib["dist_c"]
Kp = calib["Kp"]
R = calib["R"]
t = calib["t"]

files = sorted(glob.glob(os.path.join(scan_dir, "*.npz")))
path = files[-1]
scan = np.load(path)
print(path)

up, valid = decode_coarse(scan["col_pos"], scan["col_neg"], proj_width, decode_k, valid_thresh) # flipping because camera is picking things up flipped
rays = pixel_rays(Kc, dist_c, camera_width, camera_height)
A, B, D0, tz = pixel_coeffs(rays, Kp, R, t)
Z = depth_map(up, valid, A, B, D0, tz, z_min, z_max)
points = point_cloud(Z, rays)

print("this fraction of points have a depth")
print(len(points)/( camera_width * camera_height))
print("=============================")
print("depth range (in meters)")
print(np.nanmin(Z)) 
print("to")
print(np.nanmax(Z))