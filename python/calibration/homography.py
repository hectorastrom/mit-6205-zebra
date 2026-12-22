import numpy as np

def normalize(arr):
    x_centroid = 0
    y_centroid = 0

    N = len(arr)

    for j in range(N):
        x_centroid += arr[j][0]
        y_centroid += arr[j][1]

    x_centroid = x_centroid / N
    y_centroid = y_centroid / N

    mean_dist_sum = 0
    dist_arr = np.full((N, 2), 0.0)

    for i in range(N):
        x_sub_centroid = arr[i][0] - x_centroid
        y_sub_centroid = arr[i][1] - y_centroid

        dist_arr[i][0] = x_sub_centroid
        dist_arr[i][1] = y_sub_centroid

        x_sub_centroid_squared = x_sub_centroid ** 2
        y_sub_centroid_squared = y_sub_centroid ** 2

        dist = (x_sub_centroid_squared + y_sub_centroid_squared) ** 0.5
       

        mean_dist_sum += dist

    d_bar = mean_dist_sum/N
    s = (2 ** 0.5)/d_bar

    dist_arr = s*dist_arr

    T = [[s, 0, -s*x_centroid],
         [0, s, -s*y_centroid],
         [0, 0, 1]]

    return dist_arr, T

    
def homography(phys_coord_tup_arr, detect_coord_tup_arr):

    phys_coord_tup_arr_norm, T_p = normalize(phys_coord_tup_arr)
    detect_coord_tup_arr_norm, T_d = normalize(detect_coord_tup_arr)

    num_coords = len(phys_coord_tup_arr_norm)
    A = np.full((2 * num_coords, 9), 0.0)

    for j in range(num_coords):

        X = phys_coord_tup_arr_norm[j][0]
        Y = phys_coord_tup_arr_norm[j][1]

        u = detect_coord_tup_arr_norm[j][0]
        v = detect_coord_tup_arr_norm[j][1]

        top_row = np.array([X, Y, 1, 0, 0, 0, -u*X, -u * Y, -u])
        bot_row = np.array([0, 0, 0, X, Y, 1, -v*X, -v*Y, -v])

        A[2 * j] = top_row
        A[(2 * j) + 1] = bot_row

    # want h that makes Ah as close to zero as possible, svd

    U, S, Vt = np.linalg.svd(A)
    h = Vt[-1]

    H_bar = np.full((3, 3), 0.0)

    for idx in range(len(h)):
        H_bar[idx//3][idx%3] = h[idx]

    H = np.linalg.inv(T_d) @ H_bar @ T_p

    H = H/H[2][2]

    return H

def apply_homography(H, N_points):

    len_N = len(N_points)

    ones = np.full(len_N, 1)

    homogenized = np.column_stack((N_points, ones))

    uj_vj_wj = np.full((len_N, 3), 0.0)
    uj_vj_1 = np.full((len_N, 3), 0.0)

    for row in range(len_N):
        uj_vj_wj[row] = H @ homogenized[row]
        uj_vj_1[row] = uj_vj_wj[row] / uj_vj_wj[row][2]
    
    

    return uj_vj_1[:,:2]

def reprojection_error(H, src, dst):

    mapped = apply_homography(H, src)
    number_points = len(src)

    e_arr = np.full(number_points, 0.0)

    RMS = 0

    for i in range(number_points):
        u_diff = mapped[i][0] - dst[i][0]
        v_diff = mapped[i][1] - dst[i][1]

        e_i_sqaured = ((u_diff)**2 + (v_diff)**2)
        RMS += e_i_sqaured/number_points

    return RMS**0.5