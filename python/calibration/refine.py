import numpy as np
from rotations import matrix_to_rotvec, rotvec_to_matrix
from scipy.optimize import least_squares
from camera_model import project_points

def pack_params(K, dist, Rs, ts):
    
    k1, k2 = dist
    
    fx = K[0][0]
    gam = K[0][1]
    cx = K[0][2]
    fy = K[1][1]
    cy = K[1][2]

    n = len(ts)
    p = np.zeros(7 + 6 * n)

    p[0] = fx
    p[1] = fy
    p[2] = gam
    p[3] = cx
    p[4] = cy
    p[5] = k1
    p[6] = k2

    for i in range(n):

        mtrv_Ri = matrix_to_rotvec(Rs[i])

        p[6 * i + 7] = mtrv_Ri[0]
        p[6 * i + 8] = mtrv_Ri[1]
        p[6 * i + 9] = mtrv_Ri[2]
        p[6 * i + 10] = ts[i][0]
        p[6 * i + 11] = ts[i][1]
        p[6 * i + 12] = ts[i][2]

    return p

def unpack_params(p, n):

    K = np.zeros((3, 3))

    # fx = K[0][0]
    # gam = K[0][1]
    # cx = K[0][2]
    # fy = K[1][1]
    # cy = K[1][2]
    # p[0] = fx
    # p[1] = fy
    # p[2] = gam
    # p[3] = cx
    # p[4] = cy
    # p[5] = k1
    # p[6] = k2

    K[0][0] = p[0]
    K[0][1] = p[2]
    K[0][2] = p[3]
    K[1][1] = p[1]
    K[1][2] = p[4]
    K[2][2] = 1

    Rs = []
    ts = []

    dist = (p[5], p[6])

    for i in range(n):
        Rs.append(rotvec_to_matrix(p[7+6*i:10+6*i]))
        ts.append(p[10+6*i:13+6*i])
        
    return K, dist, Rs, ts

def residuals(p, M, obs_list):

    n = len(obs_list)

    final_list = []
    
    K, dist, Rs, ts = unpack_params(p, n)

    for i in range(n):
        final_list.append(project_points(K, (0, 0), Rs[i], ts[i], M) - obs_list[i])


    final_list = np.concatenate(final_list)
    return final_list.ravel()



def refine_camera(K0, Rs0, ts0, M, obs_list):

    p0 = pack_params(K0, (0, 0), Rs0, ts0)

    sol = least_squares(residuals, p0, args=(M, obs_list), method="lm", x_scale="jac")

    print("rms before is")
    print(np.sqrt(np.mean(residuals(p0, M, obs_list) ** 2)))
    print("rms after is")
    print(np.sqrt(np.mean(residuals(sol.x, M, obs_list)**2)))
        

    n = len(obs_list)
    K, dist, Rs, ts = unpack_params(sol.x, n)



    return K, dist, Rs, ts