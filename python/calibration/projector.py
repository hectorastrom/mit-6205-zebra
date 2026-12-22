from psychopy import visual
from config import proj_width, proj_height, projector_screen, projector_settle_frames
import numpy as np

def open_projector():
    

    win = visual.Window(
        size=[proj_width, proj_height],
        screen=projector_screen,
        units='pix',
        fullscr=True,
        color=[-1, -1, -1],  # black background
    )

    pattern_stim = visual.ImageStim(
        win=win,
        size=(proj_width, proj_height),
        interpolate=False
    )
    for _ in range(projector_settle_frames):
        win.flip()
    return win, pattern_stim

def close_projector(win):

    win.close()
    

def show_image(rgb_3d_array, frames, win, pattern_stim):
    pattern_stim.image = np.flipud(rgb_3d_array)

    for _ in range(frames):
        
        pattern_stim.draw()
        win.flip()
