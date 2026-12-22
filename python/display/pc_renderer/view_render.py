from render import render_all
import numpy as np
import matplotlib.pyplot as plt
import sys

theta = int(sys.argv[1])

print(f"rendering at {theta=}")
plt.imshow(np.reshape(render_all(theta=theta)["frame_buffer"], (180, 320)), cmap="gray")
plt.show()


