import argparse
import sys
from typing import Optional, List


class Args(argparse.Namespace):
    script: Optional[str]
    script_args: List[str]

    jupyter: bool
    zeus: str

    package: bool
    dir: str
    main: Optional[str]
    embed: bool

    listen: bool

    socket: bool


parser = argparse.ArgumentParser(description="Hermes interface")
parser.add_argument("--script", type=str, help="file to act on")

parser.add_argument("--listen", action="store_true", help="internal")

parser.add_argument("--jupyter", action="store_true", help="internal")
parser.add_argument("--zeus", type=str, help="zeus location")

parser.add_argument("--socket", action="store_true", help="internal")

parser.add_argument("--package", action="store_true")
parser.add_argument("--dir", type=str, help="package directory", default="src")
parser.add_argument("--main", type=str, help="package mainfile", default=None)
parser.add_argument("--embed", action="store_true", help="internal")
parser.add_argument("--raw", action="store_true", help="internal")

argv = sys.argv[1:]

if "--" in argv:
    sep = argv.index("--")
    wrapper_argv = argv[:sep]
    script_args = argv[sep + 1 :]
else:
    wrapper_argv = argv
    script_args = []

args = parser.parse_args(wrapper_argv, namespace=Args())
args.script_args = script_args
