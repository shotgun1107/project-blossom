"""Install the privately distributed Pi packages using the pinned public hashes."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


def digest(file):
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--packages", type=Path, help="Use an existing verified release directory")
    args = parser.parse_args()
    here = Path(__file__).resolve().parent
    vendor = here / "vendor"
    release = json.loads((vendor / "release.json").read_text(encoding="utf-8"))
    root = here.parents[1]
    temp = root / "build/tmp"
    temp.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=temp) as folder:
        for pkg in release.values():
            file = vendor / pkg["file"]
            if file.is_file() and digest(file) == pkg["sha256"]:
                continue
            if args.packages:
                source = args.packages.resolve() / file.name
            else:
                subprocess.run(["gh", "release", "download", "v0.1.0", "--repo", "shotgun1107/pi-quality",
                                "--pattern", file.name, "--dir", folder], check=True)
                source = Path(folder) / file.name
            if digest(source) != pkg["sha256"]:
                raise ValueError("Package digest mismatch: " + file.name)
            shutil.copyfile(source, file)
    npm = shutil.which("npm.cmd" if os.name == "nt" else "npm")
    if not npm:
        raise RuntimeError("Install Node and npm before installing Pi Quality.")
    subprocess.run([npm, "ci", "--offline", "--ignore-scripts", "--no-audit", "--no-fund"],
                   cwd=here, check=True)


if __name__ == "__main__":
    main()
