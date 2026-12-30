<div align="center">
<h1>
<picture>
  <img alt="Helix" height="90" src="./assets/image.png">
</picture>
</h1>
</div>


<table style="width: 100%; table-layout: fixed;">
  <colgroup>
    <col style="width: 60%;">
    <col style="width: 60%;">
  </colgroup>
  <tr>
    <td style="vertical-align: top;">
      <img src="./assets/3d.png" alt="Zeus screenshot"
           style="max-width: 100%; height: auto;">
    </td>
    <td style="vertical-align: center;">
      <strong>Zeus</strong> is a visualization tool for python scripts and Jupyter notebooks, built on top of the [dvui library](https://github.com/david-vanderson/dvui). Instead of rendering the outputs of ipython kernels through web views, it uses native windows to provide a performant viewer for several output modalities. Zeus hooks into an ipython kernel and modifies it such that its outputs can be parsed and rendered. </br></br>
      Zeus supports several output formats: 
      <ul>
        <li> text
        <li> images
        <li> tables 
        <li> arrays
        <li> video
        <li> 3d mesh/gltf data
        <li> dynamic tables with plots
      </ul>
    </td>
  </tr>
</table>
 
<!-- Zeus is a visualization tool for python scripts and Jupyter notebooks, built on top of the [dvui library](https://github.com/david-vanderson/dvui). Instead of rendering the outputs of ipython kernels through web views, it uses native windows to provide a performant viewer for several output modalities. Zeus hooks into an ipython kernel and modifies it such that its outputs can be parsed and rendered.   -->


## Demo 

The demo shows how zeus can be used to render the outputs of a python kernel, that reads and runs code chunks behind a TCP listener. Video compression for GitHub makes the image quality way worse. 

https://github.com/user-attachments/assets/1fccf7ba-38a7-45ca-81b3-22fa0c748018



## Usage 

It is intended to for two main use cases
1. interactive python development: run code chunks through a kernel and render the outputs, similar to Jupyter notebooks
2. rich output panel for python programs: run regular python script and let zeus interpret the outputs

### Kernel behind tcp listener

```bash
zeus [--uv] [--stdout] [--port PORT]
```
Act like a Jupyter server. Start a python kernel behind a TCP listener on port `PORT` (default 3213). Code chunks sent to the server are executed by the kernel and outputs are rendered by zeus. If the `--uv` option is specified, the python venv is resolved via the `uv run` command. Otherwise it uses the _active_ venv. If the `--stdout` flag is set the outputs are echoed to stdout instead of rendered. In order for this to work, you will need at the `ipython` package in
your venv. 


### From inside Jupyter notebooks
Add the following code as the first cell in your Jupyter notebook with !!ZEUS!! replaced by the location where you installed the
zeus binary.

```python
import sys
import subprocess
from io import BytesIO
old_argv = sys.argv
zeus = !!ZEUS!!
payload = subprocess.run([zeus,"--emit"],capture_output=True).stdout
reader = BytesIO(payload)
n = int.from_bytes(reader.read(8),"little")
code = reader.read(n).decode()
old_stdin = sys.stdin
try:
    sys.stdin = reader
    sys.stdin.buffer = reader
    sys.argv = [sys.argv[0], "--jupyter", "--zeus", zeus]
    exec(code)
except SystemExit as e:
    if e.code not in (None, 0):
        raise
finally:
    sys.stdin = old_stdin
    sys.argv = old_argv
    p = sys._parser  
```
Then the results of the cells will be parsed by a zeus window. The `print` function still writes into the notebook file. The first cell exposes a function `p` which triggers parsing by zeus. 


### As a script runner and log writer
```bash
zeus [--uv] [--stdout] FILE [...ARGS]
```
Render `FILE` with zeus. If `FILE` has a `.py` extention, the script is run by zeus and outputs are captured and rendered. `ARGS` are arguments passed to the script. If `FILE` has another extension, it will be interpreted as a blob and zeus will try to render it. This only works if the blob has the correct byte encoding.

Example usage
```bash
zeus examples/ex.py
```
(run the script and render the outputs, use e.g. the script from the repo)

```bash
zeus --stdout script.py --lr 0.01 --hdim 32 > logs.blob
zeus logs.blob 
```
(first run the script and record the output with compatible encoding to the file `logs.blob`, then replay the logs with zeus)


<!-- ### Package python modules into zipfiles -->

<!-- ```bash -->
<!-- zeus --package --dir DIR [--main MAIN] -->
<!-- ``` -->
<!-- Package the python module in directory `DIR` into a zip format (comes out via stdout). `--main` specifies the -->
<!-- main entry point for the module. If not specified, use `DIR/__main__.py`. --> 

### Window controls

```
?           -- help menu
q           -- quit application
v           -- switch between vertical and horizontal layout
k           -- kill python kernel + restart
r           -- reset the memory of arena
l           -- lock the output output pane
e           -- interrupt python interpreter (SIGINT)
w           -- toggle selection widgets
s           -- toggle stdout pane
t           -- focus stdout pane
mousewheel  -- zoom images
escape      -- quit application
```

## Installation

### Prebuilt binaries 

1. Download the binary from the tagged release for your system.
2. Give the file execution rights.
Done.  

### Building form source 

Dependencies:
- `zig` version 0.16.0  

On Linux you will need the following packages for dynamic linking:
- `libfreetype`
- `libx11`
- `libxext`
- `libxfixes`
- `libxrandr`
- `libgl`
- `libegl`

These can be installed on Ubuntu as 
```bash
sudo apt install -y libfreetype6-dev libx11-dev libxext-dev libxfixes-dev libxrandr-dev libgl-dev libegl-dev
```
See also the [nix flake](./flake.nix) which contains a devshell with all dependencies. 

After the dependencies are set up run the steps
1. Clone the repo and `cd` into it.
2. Running `zig build --release=fast` should produce the binary at `zig-out/bin/zeus`.


## Design 

Zeus is designed to be non-invasive, i.e. the python code does not need specific decorators or packages to produce rich output. Instead, the built-in `print` function is rewired, [see here](./hermes/kernel.py). 

The project comes in two components.

- [zeus](./src): a zig/C program that handles UI and parses the outputs of python. 

- [hermes](./hermes): a python package that modifies python scripts and kernels such that they produce outputs that can be parsed by zeus. 

Whenever zeus is invoked, it creates a child process that runs the python process through the hermes library. Hermes modifies and instructs the python program to interact with zeus.


## Vendored Components 

- tweaked [dvui library](https://github.com/david-vanderson/dvui) 
- [raylib gltf viewer](https://github.com/w84death/gltf-viewer)
- [JetBrains Mono font](https://www.jetbrains.com/lp/mono/)
