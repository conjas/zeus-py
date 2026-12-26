from typing import BinaryIO
from .typ import Types, tensor_check, Channel


n = Types()


class _Stream:
    file: BinaryIO
    # channels: dict[str, Channel]
    channels: dict

    def __init__(self, file, d):
        self.file = file
        self.channels = d

    @classmethod
    def default(cls, file):
        n.init()
        d = {}
        d["txt"] = n.Txt(len(d), file)
        d["array"] = n.Array(len(d), file)
        d["df"] = n.Df(len(d), file)
        d["video"] = n.Video(len(d), file)
        d["mesh"] = n.Mesh(len(d), file)
        d["png"] = n.Png(len(d), file)
        d["table"] = n.Table(len(d), file)
        return _Stream(file, d)

    def write(self, data):
        self.channels["txt"].parse(self.file, data)
        self.file.flush()

    def isatty(self):
        return True

    @property
    def buffer(self):
        return self.file

    def flush(self):
        self.file.flush()

    def parse(self, *res, _file=None, end="\n"):
        if len(res) == 1:
            res = res[0]

        if tensor_check(res):
            self.channels["array"].parse(self.file, res)
        elif isinstance(res, n.DF):
            self.channels["df"].parse(self.file, res)
        elif (
            isinstance(res, (tuple, list))
            and len(res) == 4
            and all(tensor_check(r) for r in res)
            and res[-1].ndim == 4
        ):
            self.channels["video"].parse(self.file, res)
        elif (
            isinstance(res, tuple)
            and len(res) == 3
            and all(tensor_check(x) for x in res)
        ):
            self.channels["mesh"].parse(self.file, res + ("",))
        elif (
            isinstance(res, tuple)
            and len(res) == 4
            and all(tensor_check(x) for x in res[:-1])
            and isinstance(res[-1], str)
        ):
            self.channels["mesh"].parse(self.file, res)
        elif isinstance(res, tuple) and tensor_check(res[0]):
            self.channels["array"].parse(self.file, res)
        elif isinstance(res, tuple) and res[0] == "table" and isinstance(res[1], tuple):
            self.channels["table"].parse(self.file, res[1])
        elif res is not None:
            self.write(str(res)[:1000] + end)

        self.channels["png"].parse(self.file, None)
        self.flush()


STREAM = _Stream
