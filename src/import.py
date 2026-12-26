import importlib.abc
import importlib.util
import io
import sys
import zipfile


def read_exact(n):
    data = sys.stdin.buffer.read(n)
    if len(data) != n:
        raise EOFError(f"expected {n} bytes, got {len(data)}")
    return data


archive_len = int.from_bytes(read_exact(8), "little")
archive = read_exact(archive_len)
# data = sys.stdin.buffer.read1()
# archive = data
# name_len = int.from_bytes(data[:8], "little")
# name = data[8 : 8 + name_len].decode()
# archive = data[8 + name_len :]
# sys.argv[0] = name


class Loader(importlib.abc.Loader):
    def __init__(self, source, filename, is_package):
        self.source = source
        self.filename = filename
        self.is_package = is_package

    def create_module(self, spec):
        return None

    def get_code(self, _fullname):
        return compile(self.source, self.filename, "exec")

    def exec_module(self, module):
        module.__file__ = self.filename
        if self.is_package:
            module.__path__ = [self.filename.rpartition("/")[0]]
        exec(self.get_code(module.__name__), module.__dict__)


class Finder(importlib.abc.MetaPathFinder):
    def __init__(self, archive):
        self.zip = zipfile.ZipFile(io.BytesIO(archive))

    def find_spec(self, fullname, _path=None, _target=None):
        base = fullname.replace(".", "/")
        for filename, is_package in (
            (base + "/__init__.py", True),
            (base + ".py", False),
        ):
            try:
                source = self.zip.read(filename)
            except KeyError:
                continue

            origin = "<embedded>/" + filename
            return importlib.util.spec_from_loader(
                fullname,
                Loader(source, origin, is_package),
                origin=origin,
                is_package=is_package,
            )
        return None


zf = zipfile.ZipFile(io.BytesIO(archive))
sys.meta_path.insert(0, Finder(archive))
source = zf.read("__main__.py")
exec(compile(source, "<embedded>/__main__.py", "exec"), {"__name__": "__main__"})
