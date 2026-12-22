import numpy as np
from camera_model import undistort_points

def pixel_rays(Kc, dist_c, width, height):

    ys, xs = np.mgrid[0:height, 0:width]

    pairs_array = np.column_stack((xs.ravel(), ys.ravel()))

    und_pts = undistort_points(Kc, dist_c, pairs_array)
    und_pts = np.column_stack((und_pts, np.ones(len(und_pts))))

    und_pts = und_pts.reshape(height, width, 3)
    return und_pts

def pixel_coeffs(rays, Kp, R, t):
    p = rays @ R.T

    fx = Kp[0][0]
    gam = Kp[0][1]
    cx = Kp[0][2]

    A = fx*p[:,:,0] + gam*p[:,:,1] + cx*p[:,:,2]
    B = p[:,:,2]

    D0 = -(fx*t[0] + gam*t[1] + cx*t[2])
    tz = t[2]

    return A, B, D0, tz

def depth_map(up, valid, A, B, D0, tz, z_min, z_max):

    num = D0 + tz * up
    den = A-B*up

    Z = num/den
    height = len(Z)
    width = Z.size // height
    for i in range(height):
        for j in range(width):
            if (not valid[i, j] or Z[i, j] > z_max or z_min > Z[i, j]):
                Z[i, j] = np.nan

    return Z

def point_cloud(Z, rays):
    

    X = Z * rays[:, :, 0]
    Y = Z * rays[:, :, 1]

    good = np.isnan(Z) == False

    points = np.column_stack((X[good], Y[good], Z[good]))

    return points
