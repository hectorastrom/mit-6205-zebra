from math import log2, ceil

proj_width = 1280
proj_height = 720

camera_width = 320
camera_height = 180

grab_flush_seconds = 0.5
hold_frames = 30
projector_settle_frames = 600



num_bits_col = ceil(log2(proj_width))
num_bits_row = ceil(log2(proj_height))

projector_screen = 1

camera_exposure = -4

camera_index = 0

camera_warmup_frames = 30

camera_manual_exposure_value = 0.25



scan_dir = "../calibration_outputs/captures"
calib_pose_dir = "../calibration_outputs/calibration_poses"
calib_output_path = "../calibration_outputs/calibration_npzs/calibration.npz"
test_photo_dir = "../calibration_outputs/test_photos"


decode_k = 3

corner_window_h = 6

z_min = 0.2
z_max = 2.0

fpga_or_webcam = True

SERIAL_PORT_NAME = "COM5"
BAUD_RATE = 115200
grab_settle_seconds = 0.5
serial_timeout = 10

capture_name_format = "scan_%Y%m%d_%H%M%S.npz"

valid_thresh = 15 #TODO

calib_square_width = 0.0203 # in meters
calib_grid_num_x_inner_corners = 9
calib_grid_num_y_inner_corners = 6

inner_corner_coordinates = []

window_tuple = (3, 3)

for j in range(calib_grid_num_y_inner_corners):
    for i in range(calib_grid_num_x_inner_corners):
        
        x_coord = (i + 1) * calib_square_width
        y_coord = (j + 1) * calib_square_width
        
        inner_corner_coordinates.append((x_coord, y_coord))

