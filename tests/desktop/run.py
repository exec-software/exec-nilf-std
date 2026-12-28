#!/usr/bin/env python3
"""Compile both SDK consumers and run them against their matching Linux interpreter."""

from argparse import ArgumentParser
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


HERE = Path(__file__).resolve().parent
STDLIB = HERE.parents[1] / "src"


def check(tools: Path, fixture: Path, binary: bool, compile_only: bool):
    with TemporaryDirectory(prefix="nilstd-") as directory:
        temp = Path(directory).resolve()
        image = temp / "test.nil"
        command = [tools / "nilcompiler", "--quiet", "--no-stdlib", "--sdk-path", STDLIB,
                   "--no-bundle", "-o", image]
        if binary:
            command.append("--emit-binary-nil")
        subprocess.run([*command, fixture], cwd=temp, check=True, timeout=120)
        if not binary and fixture.suffix == ".matrix":
            # A small program can execute with unresolved generic metadata.
            # Verify both sides of the Ny/Matrix boundary in the emitted NIL.
            declarations = [line for line in image.read_text().splitlines()
                            if line.startswith("function ")]
            for function, inner in (("tests__desktop_host__optional_count", "i64"),
                                    ("nil__std__process__poll", "nil::std::process::ProcessResult")):
                signature, = (line for line in declarations if line.startswith(f"function {function}("))
                expected = f"nil::std::core::Result<nil::std::core::Option<{inner}>,text>"
                assert signature.endswith(f" -> {expected}:"), signature
        if compile_only:
            return

        files = temp / "files"
        files.mkdir(mode=0o700)
        for name in ("a", "b"):
            (files / name).write_bytes(b"abc")
        arguments = []
        if fixture.suffix == ".matrix":
            arguments = ["--", files, Path("/usr/bin/cat").resolve(strict=True)]
        run = [tools / "nilinterpreter", "--no-ai", "--memory-mode=safe", image, *arguments]
        result = subprocess.run(run, cwd=temp, timeout=60)
        if result.returncode:
            raise AssertionError(f"{fixture.name} failed at check {result.returncode}")
        assert sorted(f.name for f in files.iterdir()) == ["a", "b"]
        assert all((files / name).read_bytes() == b"abc" for name in ("a", "b"))


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("tools", type=Path, help="directory containing nilcompiler and nilinterpreter")
    parser.add_argument("--compile-only", action="store_true", help="check sources without using host providers")
    options = parser.parse_args()
    for fixture in (HERE / "data.ny", HERE / "host.matrix"):
        for binary in (False, True):
            check(options.tools.resolve(), fixture, binary, options.compile_only)
            print(f"{fixture.name} ({'binary' if binary else 'text'}) passed", flush=True)


if __name__ == "__main__":
    main()
