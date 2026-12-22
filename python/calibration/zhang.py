import numpy as np

def v_ij(H, i, j):
    vij = np.zeros(6)
    vij[0] = H[0][i] * H[0][j]
    vij[1] = H[0][i] * H[1][j] + H[1][i] * H[0][j]
    vij[2] = H[1][i] * H[1][j]
    vij[3] = H[2][i] * H[0][j] + H[0][i] * H[2][j]
    vij[4] = H[2][i] * H[1][j] + H[1][i] * H[2][j]
    vij[5] = H[2][i] * H[2][j]
    return vij

def build_K(fx, gam, cx, fy, cy):
    K = np.zeros((3, 3))

    K[0][0] = fx
    K[0][1] = gam
    K[0][2] = cx
    K[1][1] = fy
    K[1][2] = cy
    K[2][2] = 1

    return K

def intrinsics(H_list):
    # first step is to build V 
    n = len(H_list)
    V = np.zeros((2 * n, 6))
    for i in range(n):
        v12 = v_ij(H_list[i], 0, 1)
        v11 = v_ij(H_list[i], 0, 0)
        v22 = v_ij(H_list[i], 1, 1)
        row_1 = v12.T
        v11_sub_v22 = v11 - v22
        row_2 = (v11 - v22).T

        V[2 * i] = row_1
        V[2 * i + 1] = row_2

    # similar code to homography

    U, S, Vt = np.linalg.svd(V)
    b = Vt[-1]

    if b[0] < 0:
        b = -b

    B11, B12, B22, B13, B23, B33 = b

    cy = (B12*B13 - B11*B23)/(B11*B22 - B12 * B12)
    mu = B33 - (B13**2 + cy*(B12*B13 - B11*B23))/B11
    fx = (mu/B11)**0.5
    fy = ((mu*B11)/(B11 * B22 - B12 ** 2))**0.5
    gam = -B12 * fx**2 * fy/mu
    cx = (gam * cy/fy) - (B13 * fx**2/mu)

    K = build_K(fx, gam, cx, fy, cy)

    return K

def extrinsics(K, H):

    K_inv = np.linalg.inv(K)
    lam = 1/np.linalg.norm((K_inv @ H[:, 0]))
    r1 = lam * K_inv @ H[:, 0]
    r2 = lam * K_inv @ H[:, 1]
    t = lam * K_inv @ H[:, 2]

    if t[2] < 0:
        t = -t
        r1 = -r1
        r2 = -r2

    r3 = np.cross(r1, r2)
    Q = np.column_stack((r1, r2, r3))



    U, _, Wt = np.linalg.svd(Q)

    R = U @ np.diag([1, 1, np.linalg.det(U @ Wt)]) @ Wt

    return R, t