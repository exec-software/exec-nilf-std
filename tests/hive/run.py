#!/usr/bin/env python3
"""Compare a NIL graph author's output with the SDK and execute its generated main."""

from argparse import ArgumentParser
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory


HERE = Path(__file__).resolve().parent
STDLIB = HERE.parents[1] / "src"


def reference():
    from hive import Graph, fn, module

    @fn
    def centerline(depth):
        return 164 + (depth - 43) * 4

    def twice(number):
        g = Graph("twice", ["x"], public=True)
        k = g(number)
        g.ret(g.args[0] * k + k)
        return bytes(g)

    wide = Graph("large", [("a", "i64"), ("b", "i64")], result="i64", public=True)
    low = wide(-(1 << 63))
    high = wide((1 << 63) - 1)
    wide.ret(wide.args[1] - wide.args[0] + low + high)
    chain = Graph("chain", ["root"], public=True)
    total = chain.args[0]
    for i in range(70):
        total = total + chain(i)
    chain.ret(total)
    entry = Graph("main", public=True)
    dividend, divisor = entry(-23), entry(5)
    quotient, remainder = dividend / divisor, dividend % divisor
    entry.ret(quotient * 10 + remainder + 85)
    limits = Graph("limits", public=True)
    limits.ret(limits(-(1 << 31)) + limits((1 << 31) - 1))
    relay = module("relay")
    return {
        "first": relay + twice(2),
        "second": relay + twice(-8193),
        "wide": relay + bytes(wide),
        "chain": relay + bytes(chain),
        "main": module("generated") + bytes(entry),
        "bundle": relay + twice(-8193) + bytes(wide) + bytes(limits),
        "inline": bytes(centerline),
    }


def check(tools, route, expected):
    with TemporaryDirectory(prefix="nilstd-hive-") as directory:
        work = Path(directory).resolve()
        compile_nil = [tools / "nilcompiler", "-q", "--no-stdlib", "--sdk-path", STDLIB]
        interpret = [tools / "nilinterpreter", "--no-ai", "--memory-mode=safe"]
        modes = {"text": ["--no-bundle"], "binary": ["--no-bundle", "--emit-binary-nil"],
                 "native": ["--native"]}
        for name in ("author", "refusals"):
            image = work / (name if route == "native" else name + ".nil")
            subprocess.run([*compile_nil, *modes[route], "-o", image, HERE / f"{name}.ny"],
                           cwd=work, timeout=120, check=True)
            command = [image] if route == "native" else [*interpret, image]
            result = subprocess.run(command, cwd=work, timeout=60)
            if result.returncode:
                raise AssertionError(f"{route} {name} failed at check {result.returncode}")
        for name, data in expected.items():
            source = work / f"{name}.hvb"
            actual = source.read_bytes()
            if actual != data:
                raise AssertionError(f"{name} differs from the SDK\n{actual.hex()}\n{data.hex()}")
            image = work / f"{name}.nil"
            subprocess.run([*compile_nil, "--no-bundle", "-o", image, source],
                           cwd=work, timeout=120, check=True)
            if name == "main":
                result = subprocess.run([*interpret, image], cwd=work, timeout=60)
                if result.returncode != 42:
                    raise AssertionError(f"authored main returned {result.returncode}, expected 42")
        for extension in ("ny", "matrix"):
            source = work / f"consume.{extension}"
            source.write_bytes((HERE / source.name).read_bytes())
            image = work / f"{extension}.nil"
            subprocess.run([*compile_nil, "--no-bundle", "-o", image, source],
                           cwd=work, timeout=120, check=True)
            result = subprocess.run([*interpret, image], cwd=work, timeout=60)
            if result.returncode != 168:
                raise AssertionError(f"{extension} inline call returned {result.returncode}, expected 168")
    print(f"{route} passed, {len(expected)} snapshots matched, main returned 42 and both hosts returned 168",
          flush=True)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("tools", type=Path, help="directory containing nilcompiler and nilinterpreter")
    parser.add_argument("--hive-path", type=Path, help="SDK hive.zip or directory containing hive/")
    parser.add_argument("--native", action="store_true", help="also run the author as an LLVM executable")
    args = parser.parse_args()
    tools = args.tools.resolve()
    location = (args.hive_path or tools / "hive.zip").resolve(strict=True)
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(location))
    expected = reference()
    for route in ("text", "binary", "native") if args.native else ("text", "binary"):
        check(tools, route, expected)


if __name__ == "__main__":
    main()
