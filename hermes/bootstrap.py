import importlib.abc
import importlib.util
import io
import sys
import zipfile

data = sys.stdin.buffer.read()
name_len = int.from_bytes(data[:8], "little")
name = data[8 : 8 + name_len].decode()
archive = data[8 + name_len :]
sys.argv[0] = name


class Loader:
    def __init__(self, source, filename, is_package):
        self.source = source
        self.filename = filename
        self.is_package = is_package

    def create_module(self, _spec):
        return None

    def exec_module(self, module):
        module.__file__ = self.filename
        if self.is_package:
            module.__path__ = [self.filename.rpartition("/")[0]]
        exec(compile(self.source, self.filename, "exec"), module.__dict__)


class Finder(importlib.abc.MetaPathFinder):
    def __init__(self, archive):
        self.zip = zipfile.ZipFile(io.BytesIO(archive))

    def find_spec(self, fullname, _path=None, _target=None):
        if fullname != "src" and not fullname.startswith("src."):
            return None

        base = fullname.replace(".", "/")
        for filename, is_package in (
            (base + "/__init__.py", True),
            (base + ".py", False),
        ):
            try:
                source = self.zip.read(filename)
            except KeyError:
                continue

            loader = Loader(source, "<embedded>/" + filename, is_package)
            return importlib.util.spec_from_loader(
                fullname,
                loader,  # ty: ignore[invalid-argument-type]
                is_package=is_package,
            )
        return None


zf = zipfile.ZipFile(io.BytesIO(archive))
sys.meta_path.insert(0, Finder(archive))
source = zf.read("__main__.py")
exec(compile(source, "<embedded>/__main__.py", "exec"), {"__name__": "__main__"})
