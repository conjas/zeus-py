# fmt: off

## send code chunks from your editor
x = 2
x

## works with numpy arrays (also torch and jax)
import numpy as np
q = np.random.randn(50, 50)
q


## arrays can be viewed
q,1
# (array,1)



## works also with big arrays
np.random.randn(10000,5000),1



## display arrays as images
y, x = np.mgrid[-6:6:0.1, -6:6:0.1]
z = np.exp(-np.hypot(x, y)**2/4) * x
z, "gaussian edge detector", "turbo"
# (array, title, colorscheme) title and colorscheme can be omitted


## image generation is fast
Y, X = np.mgrid[-10:10:0.05, -10:10:0.05]
for i in range(25):
    print(np.exp(-np.hypot(X, Y) / (i + 1)*np.cos(X)*np.sin(Y)),f"frame {i}", "nipy_spectral")
    



## display DataFrames
import pandas as pd
import numpy as np
N = 500
data = pd.DataFrame(
    {
        "c": np.random.choice(["a", "b", "c"], size=N),
        "x": np.random.uniform(size=N),
        "y": np.random.normal(size=N),
        "1": np.random.normal(size=N),
        "2": np.random.normal(size=N),
        "3": np.random.normal(size=N),
        "4": np.random.normal(size=N),
    }
)
data
# (plot on the right of the table acts as a table scrubber)


## display tables with live updates
import numpy as np 
import time
print("table", ("id", "exp", "square", "log"))
for i in range(30):
    print("table", (i, np.exp(-i), i**2, np.log(i + 1)))
    time.sleep(0.5)


## display video data with scrubber
import numpy as np
import matplotlib.pyplot as plt
x = np.arange(60)
y = x**2
q = 1/120
y = (1-np.exp(-x/30))*np.sin(x/5)
z = np.random.randn(10, 10, 10).clip(0, 1)
z = np.empty_like(z)
Y, X = np.mgrid[-10:10:0.05, -10:10:0.05]
z = np.empty_like(Y)[None].repeat(10, 0)
for i in range(len(z)):
    q = i/60
    R = np.hypot(X, Y)
    z[i] = np.exp(-R / 10) * np.sin(R - 12 * np.pi * q)
z = (z - z.min()) / (z.max() - z.min())
z = plt.matplotlib.colormaps["magma"](z, bytes=True)
x, y, np.empty(0), z
# x,y = plot data for scrubber, z = 4d array with video frames




## display 3d mesh data 
import numpy as np
import io
z = np.random.randn(12, 12)
y, x = np.mgrid[-6:6:0.1, -6:6:0.1]
z = np.exp(-np.hypot(x, y)**2/4) * x *3
# x,y,z = coordinates for 3d mesh, title, colorscheme
x, y, z, "gaussian edge detector"



## 3d rendering is fast
import numpy as np
import time
x = np.linspace(-5, 5, 60)
y = np.linspace(-5, 5, 60)
X, Y = np.meshgrid(x, y)
n = 3 * 30
for i in range(n):
    q = i / 10
    R = np.hypot(X, Y)
    # Z = np.exp(-R / 5) * np.sin(R - 12 * np.pi * q)
    Z = np.exp(np.sin(X - q) * np.cos(Y-q))
    time.sleep(1/30)
    print(X, Y, Z, f"frame {i}")
