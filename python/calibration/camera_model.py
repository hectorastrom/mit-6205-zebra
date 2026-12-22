import numpy as np

def project_points(K, dist, R, t, M):
    P = M @ R.T + t

    x = P[:, 0]/P[:, 2]
    y = P[:, 1]/P[:, 2]

    k1 = dist[0]
    k2 = dist[1]

    r_sqr = x**2 + y**2
    d = 1 + k1*r_sqr + k2*r_sqr**2
    xd = x * d
    yd = y * d

    fx = K[0][0]
    gam = K[0][1]
    cx = K[0][2]
    fy = K[1][1]
    cy = K[1][2]

    u = fx * xd + gam * yd + cx
    v = fy*yd + cy

    return np.column_stack((u, v))

   

def undistort_points(K, dist, uv):

    fx = K[0][0]
    gam = K[0][1]
    cx = K[0][2]
    fy = K[1][1]
    cy = K[1][2]

    k1, k2 = dist

    u = uv[:, 0]
    v = uv[:, 1]

    yd = (v - cy)/fy
    xd = ((u - cx) - gam*yd)/fx

    x = xd
    y = yd

    for _ in range(10):
       r_sqr = x**2 + y**2
       d = 1 + k1*r_sqr + k2*r_sqr**2
       x = xd/d
       y = yd/d

    return np.column_stack((x, y))