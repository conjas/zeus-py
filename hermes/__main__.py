import sys
import subprocess
from pathlib import Path
import shutil
import os
from .kernel import jupyter, script, listener, socket
from .package import package
from .args import args


def main():
    # sys.stderr.write("hi!!!\n")
    # sys.stderr.flush()
    if args.script:
        script(args.script, sys.stdout.buffer, *args.script_args)
    elif args.listen:
        listener()
    elif args.jupyter:
        p = jupyter(args.zeus)
        sys._parser = p  # ty: ignore[unresolved-attribute]
    elif args.package:
        package(
            dir=args.dir,
            mainF=args.main,
            embed=args.embed,
            args=" ".join(args.script_args),
            raw=args.raw,
        )

    elif args.socket:
        socket()

    return 0


if __name__ == "__main__":
    sys.exit(main())
