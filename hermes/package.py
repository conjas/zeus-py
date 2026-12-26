import shlex
import sys
import io, zipfile, pathlib
from typing import Optional

s = """
import sys
import builtins
sys.stdout.reconfigure(newline="\\n")  # ty:ignore[unresolved-attribute]
sys.stdout.reconfigure(encoding="utf-8")  # ty:ignore[unresolved-attribute]
sys.stdout = _Stream.default(sys.stdout.buffer)
builtins.print = sys.stdout.parse
try:
    import matplotlib.pyplot as plt

    plt.show = lambda: sys.stdout.channels["png"].parse(sys.stdout.file)  # ty: ignore[invalid-assignment]
except:
    pass
"""

FIXED_TIME = (1980, 1, 1, 0, 0, 0)  # ZIP's earliest supported date


def add_file(zf, archive_name, data):
    info = zipfile.ZipInfo(archive_name, date_time=FIXED_TIME)
    info.compress_type = zipfile.ZIP_DEFLATED
    zf.writestr(info, data)


def package(
    dir: str, mainF: Optional[str] = None, embed=False, args: str = "", raw=False
):
    zbuf = io.BytesIO()
    name = dir
    dir = pathlib.Path(dir).name
    # dir = "src"
    with zipfile.ZipFile(zbuf, "w", zipfile.ZIP_DEFLATED) as zf:
        for path in pathlib.Path(name).resolve().glob("*.py"):
            if path.is_file():
                add_file(zf, f"{dir}/{path.name}", path.read_bytes())
                sys.stderr.write(f"adding file {path.name}\n")

        if not pathlib.Path(f"{name}/__init__.py").exists():
            add_file(zf, f"{dir}/__init__.py", b"")
            sys.stderr.write(f"adding file {dir}/__init__.py\n")

        if mainF is not None:
            main = pathlib.Path(mainF).read_text()
        else:
            mainF = f"{dir}/__main__.py"
            main = f'import runpy; runpy.run_module("{dir}", run_name="__main__")'
        if embed:
            p = pathlib.Path(__file__).parent.resolve()
            add_file(zf, f"{dir}/typ.py", (p / "typ.py").read_bytes())
            add_file(zf, f"{dir}/_stream.py", (p / "stream.py").read_bytes())
            main = f"from {dir}._stream import _Stream \n" + s + main
            mainF = "🥑 " + mainF
        add_file(zf, "__main__.py", main.encode("utf-8"))
    sys.stderr.write(mainF + "\n")
    sys.stderr.write(args + "\n")

    payload = (
        (args.encode() + b"\n" + mainF.encode() + b"\n" + zbuf.getvalue())
        if not raw
        else zbuf.getvalue()
    )
    sys.stdout.buffer.write(payload)
