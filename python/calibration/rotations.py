import numpy as np
from math import sin, cos, acos

def rotvec_to_matrix(w):
    theta = np.linalg.norm(w)

    if theta < 10**-12:
        return np.identity(3)

    khat = w/theta

    khat_cross = np.zeros((3, 3))
    khat_cross[0][1] = -khat[2]
    khat_cross[0][2] = khat[1]
    khat_cross[1][2] = -khat[0]

    khat_cross[1][0] = khat[2]
    khat_cross[2][0] = -khat[1]
    khat_cross[2][1] = khat[0]

    R = np.identity(3) + sin(theta) * khat_cross + (1 - cos(theta)) * (khat_cross @ khat_cross)

    return R

def matrix_to_rotvec(R):

    R_trace = np.trace(R)

    inner = (R_trace - 1)/2
    if inner < -1:
        inner = -1
    elif inner > 1:
        inner = 1

    theta = acos(inner)

    if theta < 10**-12:
        return np.zeros(3)

    arr = np.array([
        R[2][1] - R[1][2],
        R[0][2] - R[2][0],
        R[1][0] - R[0][1]
    ])

    khat = 1/(2*sin(theta)) * arr

    return theta * khat
