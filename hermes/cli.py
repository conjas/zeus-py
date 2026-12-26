import os
from pathlib import Path
import sys


def main():
    hermes = Path(__file__).resolve().parent.parent
    env = os.environ.copy()
    env["PYTHONPATH"] = str(hermes) + os.pathsep + env.get("PYTHONPATH", "")
    os.execve(sys.executable, [sys.executable, "-m", "hermes"] + sys.argv[1:], env)
