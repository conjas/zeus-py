from typing import BinaryIO
from abc import ABC, abstractmethod
from enum import IntEnum
from io import BytesIO, TextIOWrapper
import struct


def tensor_check(x):
    t = type(x)
    return t.__qualname__ in ("ndarray", "Tensor", "ArrayImpl")
    tt = f"{t.__module__}.{t.__qualname__}"
    return tt in ("numpy.ndarray", "torch.Tensor", "jaxlib.xla_extension.ArrayImpl")


class types(IntEnum):
    txt = 0
    array = 1
    png = 2
    compound = 3
    three_d = 4
    panda = 5
    table = 6


class Channel(ABC):
    id: int

    @abstractmethod
    def __init__(self, id: int, type: types, file: BinaryIO) -> None:
        pass

    @abstractmethod
    def parse(self, file: BinaryIO, a) -> bool:
        pass


class Types:
    Txt: type
    Array: type
    Df: type
    Video: type
    Mesh: type
    Png: type
    Table: type
    Tensor: type
    DF: type

    def init(self):
        n = self

        class Falsy:
            @classmethod
            def __isinstance__(cls, _x):
                return False

        try:
            import numpy as np

            n.Tensor = np.ndarray

            def parseArray(a, id, file):
                if isinstance(a, tuple):
                    if len(a) > 1:
                        if a[1] == 1:
                            a = a[0]
                            # match a.ndim:
                            #     case 1:
                            #         dim = 1
                            #     case 2:
                            #         dim = a.shape[1]
                            #     case _:
                            #         return False
                            if a.ndim == 1:
                                dim = 1
                            elif a.ndim == 2:
                                dim = a.shape[1]
                            else:
                                return False
                            buf = a.astype(np.float32).tobytes()
                            b = struct.pack("<B2Q", id, a.shape[0], dim)
                            file.write(b)
                            file.write(buf)
                        else:
                            _ = plt.title(a[1])
                            c = a[2] if len(a) > 2 else None
                            plt.imshow(a[0], cmap=c)
                            plt.colorbar()
                            plt.axis("off")
                            return True
                    else:
                        plt.title(f"array : {a[0].shape} {a[0].dtype}")
                        plt.imshow(a[0])
                        plt.colorbar()
                        plt.axis("off")
                        return True
                else:
                    write(file, f"array : {a.shape} {a.dtype} {a.ravel()[:3]}\n")
                    return True

            def parseVideo(a, id, file):
                t, y, q, v = a
                if len(t) != len(y):
                    return False
                t = t.astype(np.float32)
                y = y.astype(np.float32)
                q = q.astype(np.float32)
                # v = plt.matplotlib.colormaps[m](v)
                # v = (255 * v).astype(np.uint8)
                b = (
                    struct.pack(f"<B5Q", id, len(t), int(len(q) // 2), *v.shape[:-1])
                    + t.tobytes()
                    + y.tobytes()
                    + q.tobytes()
                    + v.tobytes()
                )
                file.write(b)
                return True

            def parseTable(a, self, file):
                if all(isinstance(aa, str) for aa in a) and not self.defined:
                    data = ",".join(a).encode()
                    b = struct.pack("<BQ", self.id, len(data)) + data
                    file.write(b)
                    self.defined = True
                    self.len = len(a)
                    write(file, f"registered heading {a}\n")
                    return True
                elif all(isinstance(aa, float | int) for aa in a) and self.defined:
                    if len(a) == self.len:
                        b = (
                            struct.pack("<BQ", self.id, len(a))
                            + np.array(a, dtype=np.float32).tobytes()
                        )
                        file.write(b)
                        return True
                    else:
                        return False
                else:
                    return False

        except:
            n.Tensor = Falsy

            def parseArray(_a, _id, _file):
                pass

            def parseVideo(_a, _id, _file):
                pass

            def parseTable(_a, _id, _file):
                pass

        try:
            import trimesh

            def parseMesh(aa, id, file):
                X, Y, Z, title = aa
                if len(X.flat) == len(Y.flat) == len(Z.flat):
                    # mesh = surface_to_glb_vertex_colors(X, Y, Z)
                    X = np.asarray(X)
                    Y = np.asarray(Y)
                    Z = np.asarray(Z)

                    if X.shape != Y.shape or X.shape != Z.shape:
                        raise ValueError("X, Y, and Z must have identical shapes")

                    rows, cols = Z.shape

                    # One shared vertex for every grid point
                    vertices = np.column_stack(
                        [
                            X.ravel(),
                            Y.ravel(),
                            Z.ravel(),
                        ]
                    )

                    vertex_index = np.arange(rows * cols).reshape(rows, cols)

                    # Grid corners
                    a = vertex_index[:-1, :-1]
                    b = vertex_index[:-1, 1:]
                    c = vertex_index[1:, 1:]
                    d = vertex_index[1:, :-1]

                    # Two triangles per grid cell
                    faces = np.vstack(
                        [
                            np.column_stack([a.ravel(), b.ravel(), c.ravel()]),
                            np.column_stack([a.ravel(), c.ravel(), d.ravel()]),
                        ]
                    )

                    norm = plt.matplotlib.colors.Normalize(vmin=Z.min(), vmax=Z.max())
                    vertex_colors = plt.matplotlib.colormaps["viridis"](norm(Z.ravel()))
                    vertex_colors = np.round(vertex_colors * 255).astype(np.uint8)

                    mesh = trimesh.Trimesh(
                        vertices=vertices,
                        faces=faces,
                        process=False,
                    )
                    mesh.visual = trimesh.visual.ColorVisuals(  # ty:ignore[possibly-missing-submodule]
                        mesh=mesh,
                        vertex_colors=vertex_colors,
                    )
                    buf = BytesIO()
                    buf: bytes = mesh.export(buf, "glb")  # ty:ignore[invalid-assignment]
                    t = title.encode()
                    b = struct.pack("<BQQ", id, len(t), len(buf)) + t + buf
                    file.write(b)
                    return True
                else:
                    return False

        except:

            def parseMesh(_a, _id, file):
                write(file, f"install `trimesh` for 3d support\n")

        try:
            import matplotlib.pyplot as plt

            def capture(_a, id, file):
                if plt.gca().has_data():
                    with BytesIO() as buf:
                        t = plt.gca().title._text.encode()  # ty:ignore[unresolved-attribute]
                        # write(file, t.decode())
                        plt.savefig(buf, format="png", bbox_inches="tight")
                        plt.close()
                        buf.seek(0)
                        data = buf.read()
                        b = struct.pack("<BQQ", id, len(t), len(data)) + t + data
                        file.write(b)
                return False

        except:

            def capture(_a, _id, _file):
                pass

        try:
            import pandas as pd

            n.DF = pd.DataFrame

            def parseDf(a, id, file):
                buf = BytesIO()
                a.to_csv(buf, float_format="%.4f", lineterminator="\n")
                buf = buf.getbuffer()
                x, y = a.shape
                b = struct.pack("<BQQQ", id, x, y, len(buf)) + buf
                file.write(b)
                return True

        except:
            n.DF = Falsy

            def parseDf(_a, _id, _file):
                pass

        def write(file, data):
            data = data.encode()
            b = struct.pack("<BQ", 0, len(data)) + data
            file.write(b)

        class Array(Channel):
            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.array)
                file.write(b)

            # changed signature for compatibility with python below 3.10
            # def parse(self, file, a: Tensor | tuple[Tensor, str | None]):
            def parse(self, file, a):
                parseArray(a, self.id, file)

        class Df(Channel):
            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.panda)
                file.write(b)

            def parse(self, file: BinaryIO, a: n.DF):
                parseDf(a, self.id, file)

        class Video(Channel):
            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.compound)
                file.write(b)

            # def parse(self, file: BinaryIO, a: tuple[Array, Array, Array, Array]):
            def parse(self, file: BinaryIO, a):
                parseVideo(a, self.id, file)

        class Mesh(Channel):
            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.three_d)
                file.write(b)

            # def parse(self, file, a: tuple[Array, Array, Array]):
            def parse(self, file, a):
                parseMesh(a, self.id, file)

        class Png(Channel):
            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.png)
                file.write(b)

            def parse(self, file, a=None):
                capture(a, self.id, file)

        class Txt(Channel):
            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.txt)
                file.write(b)

            def parse(self, file, a):
                if a is not None:
                    write(file, str(a))
                return True

        class Table(Channel):
            defined: bool = False
            len: int = 0

            def __init__(self, id: int, file: BinaryIO) -> None:
                self.id = id
                b = struct.pack("<BB", 255, types.table)
                file.write(b)

            # changed signature for compatibility with python below 3.10
            # def parse(self, file, a: tuple | list):
            def parse(self, file, a):
                parseTable(a, self, file)

        n.Txt = Txt
        n.Array = Array
        n.Df = Df
        n.Video = Video
        n.Mesh = Mesh
        n.Png = Png
        n.Table = Table
