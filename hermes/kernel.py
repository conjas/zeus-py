from .stream import _Stream
import sys


def jupyter(zeus):
    import subprocess
    import IPython
    import subprocess
    import sys
    from pathlib import Path

    sh = IPython.InteractiveShell.instance()
    sh.run_cell("%matplotlib agg")
    sh.displayhook.write_output_prompt = lambda: None  # ty: ignore[invalid-assignment]
    sh.displayhook.write_format_data = lambda _format_dict, _md_dict=None: None  # ty: ignore[invalid-assignment]
    sh.colors = "NoColor"
    p = subprocess.Popen(
        [zeus, "--stdin"],
        stdin=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        start_new_session=True,
    )
    s = _Stream.default(p.stdin)
    oldr = sh.run_cell

    def newr(*args, **kwargs):
        try:
            if args[0].startswith("def __jupyter_exec_background__():"):
                res = oldr(*args, **kwargs)
                return res
            s.write("=== cmd\n")
            s.write(str(*args) + "\n")
            s.write("*** out\n")
            res = oldr(*args, **kwargs)
            if res.success:
                s.parse(res.result)
            else:
                s.write("Error\n")
        except KeyboardInterrupt:
            print("Execution interrupted")
        except Exception as e:
            print(e)
        s.write("+++ fin\n")
        s.file.flush()
        return res

    sh.run_cell = newr  # ty: ignore[invalid-assignment]
    s.write("Greetings! \n")
    s.flush()
    return s.parse


def shell():
    try:
        import IPython
    except Exception:
        sys.stdout.write("Please install the ipython package\n")
        sys.exit(1)

    sh = IPython.InteractiveShell()
    sh.run_cell("%load_ext autoreload")
    sh.run_cell("%autoreload 2")
    sh.displayhook.write_output_prompt = lambda: None  # ty:ignore[invalid-assignment]
    sh.displayhook.write_format_data = lambda _format_dict, _md_dict=None: None  # ty:ignore[invalid-assignment]
    sh.colors = "NoColor"
    return sh


def listener():
    import time
    import builtins
    import os

    fd = sys.stdin.fileno()
    sys.path.insert(0, os.getcwd())
    sys.stdout.reconfigure(newline="\n")  # ty:ignore[unresolved-attribute]
    sys.stdout.reconfigure(encoding="utf-8")  # ty:ignore[unresolved-attribute]
    sys.stdout = _Stream.default(sys.stdout.buffer)
    sh = shell()
    builtins.print = sys.stdout.parse
    print("Greetings!!")

    while True:
        try:
            line = os.read(fd, 4096).decode()
            sys.stdout.write("=== cmd\n")
            sys.stdout.write(line + "\n")
            sys.stdout.write("*** out\n")
            t0 = time.perf_counter()
            sys.stdout.buffer.write(bytes([254]))
            sys.stdout.flush()
            res = sh.run_cell(line)
            if res.success:
                sys.stdout.parse(res.result)
        except KeyboardInterrupt:
            print("Execution interrupted")
            sys.stdout.buffer.write(bytes([254]))
        except Exception as e:
            print(e)
            # sys.stdout.buffer.write(bytes([254]))
        finally:
            sys.stdout.buffer.write(bytes([254]))
            sys.stdout.flush()
            print(f"+++ done in {time.perf_counter() - t0:.1f}s")


def socket():
    import time
    import builtins
    import os
    import socket

    SOCK = ".sock"
    try:
        os.unlink(SOCK)
    except:
        pass

    s = socket.socket(socket.AF_UNIX)
    s.bind(SOCK)
    s.listen(1)

    sh = shell()
    sys.path.insert(0, os.getcwd())
    sys.stdout.reconfigure(newline="\n")  # ty:ignore[unresolved-attribute]
    sys.stdout.reconfigure(encoding="utf-8")  # ty:ignore[unresolved-attribute]
    sys.stdout = _Stream.default(sys.stdout.buffer)
    builtins.print = sys.stdout.parse
    print("===Greetings===")

    while True:
        try:
            conn, _ = s.accept()
            line = conn.recv(4096).decode()
            sys.stdout.write("===cmd===\n")
            sys.stdout.write(line + "\n")
            sys.stdout.write("===out===\n")
            t0 = time.perf_counter()
            sys.stdout.buffer.write(bytes([254]))
            res = sh.run_cell(line)
            if res.success:
                sys.stdout.parse(res.result)
        except KeyboardInterrupt:
            print("Execution interrupted")
            sys.stdout.buffer.write(bytes([254]))
        except Exception as e:
            print(e)
            sys.stdout.buffer.write(bytes([254]))
        finally:
            sys.stdout.buffer.write(bytes([254]))
            print(f"+++ done in {time.perf_counter() - t0:.1f}s +++")
            # os._exit(0)
        # return


def script(file: str, stdin, *args: str):
    import builtins
    import runpy
    import os

    d = os.path.dirname(os.path.abspath(file))
    sys.path.insert(0, d)

    sys.stdout.reconfigure(newline="\n")  # ty:ignore[unresolved-attribute]
    sys.stdout.reconfigure(encoding="utf-8")  # ty:ignore[unresolved-attribute]
    sys.stdout = _Stream.default(stdin)
    builtins.print = sys.stdout.parse
    try:
        import matplotlib.pyplot as plt

        plt.show = lambda: sys.stdout.channels["png"].parse(sys.stdout.file)  # ty: ignore[invalid-assignment]
    except:
        pass
    sys.argv = [file, *args]
    runpy.run_path(file, run_name="__main__")
