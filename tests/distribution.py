"""Check the final package, failure paths and optional GitHub archive downloads."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
from downloads import check_folder
from package import (BRANCHES, DEFAULT, GIT_BUDGET, RELEASE_LIMIT, VERSION,
                     check_size, export_files, sha, verify)


def require(ok, message):
    if not ok:
        raise ValueError(message)


def check_limits():
    for limit in [GIT_BUDGET, RELEASE_LIMIT]:
        check_size("below limit", 1024, limit)
        for size in [0, limit, limit + 1]:
            try:
                check_size("deliberate failure", size, limit)
            except ValueError:
                continue
            raise ValueError(f"Unexpectedly accepted {size} for a {limit} limit")
    print("PASS empty and oversized files are rejected")


def check_staged(dest, exports):
    for platform in exports:
        label = BRANCHES[platform]
        folder = dest / f"v{VERSION}-{label}"
        check_folder(folder)
        actual = {p.relative_to(folder).as_posix() for p in folder.rglob("*") if p.is_file()}
        expected = set(exports[platform]) | {"README.md", "SHA256.txt"}
        if platform == "windows":
            expected.remove("NightTransit.exe")
            expected.update({"Runtime.zip", "Play Night Transit.cmd"})
        require(actual == expected, f"Wrong file list for {folder}")
        sums = (folder / "SHA256.txt").read_text().splitlines()
        require(sums == [f"{sha(folder / name)}  {name}" for name in sorted(expected - {"SHA256.txt"})],
                f"Checksum manifest failed for {folder}")
        for name, src in exports[platform].items():
            if name == "NightTransit.exe":
                runtime = folder / "Runtime.zip"
                verify(runtime, {name: src})
                cmd = (folder / "Play Night Transit.cmd").read_text(encoding="ascii")
                require(sha(src) in cmd and sha(runtime) in cmd, "Windows launcher hash mismatch")
            else:
                require(sha(folder / name) == sha(src), f"Incorrect {name}")
        print("PASS verified", label, flush=True)


def link_or_copy(path, target):
    try:
        os.link(path, target)
    except OSError:
        shutil.copy(path, target)


def check_runtime(build, exports):
    # Run the exact Windows data under the matching installed host engine.
    # This validates portable game logic, not Windows APIs or the launcher.
    if "linux" in exports:
        runtime = exports["linux"]["NightTransit.x86_64"]
    else:
        data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
        runtime = data / "godot/export_templates/4.7.2.stable/linux_release.x86_64"
    source = build / "windows"
    packs = sorted(source.glob("index.music-*.pck"))
    with tempfile.TemporaryDirectory(dir=build) as tmp:
        folder = Path(tmp)
        broken = packs[-1].name
        exe = folder / "NightTransit.x86_64"
        link_or_copy(runtime, exe)
        for path in source.glob("*.pck"):
            if path.name != broken:
                link_or_copy(path, folder / path.name)
        for damage in ("missing", "swapped"):
            if damage == "swapped":
                shutil.copyfile(packs[0], folder / broken)
            result = subprocess.run([str(folder / "NightTransit.x86_64"), "--headless", "--", "--check"],
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=30)
            require(result.returncode == 2 and f"Missing or damaged music pack: {broken}" in result.stdout,
                    f"Unexpected response to {damage} pack: {result.stdout[:500]}")
            print("PASS", damage, "pack stopped before the save or game loaded")
        # The intentionally swapped file is an independent copy.
        shutil.copyfile(packs[-1], folder / broken)
        weather = folder / "index.art-weather.pck"
        weather.unlink()  # Disposable link in this verification directory only.
        result = subprocess.run([str(exe), "--headless", "--", "--check"],
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=30)
        require(result.returncode == 2 and "Missing or damaged art pack: index.art-weather.pck" in result.stdout,
                "Missing art must fail before opening a save")
        print("PASS missing weather art stopped before loading")
        link_or_copy(source / weather.name, weather)
        books = folder / "Books"
        books.mkdir()
        for name, source_file in exports["windows"].items():
            if name.startswith("Books/"):
                shutil.copy(source_file, books / source_file.name)
        for name, source_file in exports["windows"].items():
            if name.startswith("Dictionaries/"):
                (folder / "Dictionaries").mkdir(exist_ok=True)
                link_or_copy(source_file, folder/name)
        subprocess.run([str(exe), "--headless", "--", "--check"], check=True, timeout=120,
                       env=dict(os.environ, NIGHT_TEST_BOOKS=str(books), NIGHT_DICTIONARIES=""))


def github_zip(path, folder):
    # GitHub wraps every branch archive in a directory with a generated name.
    with ZipFile(path) as archive:
        members = [item for item in archive.infolist() if not item.is_dir()]
        base = members[0].filename.split("/")[0]
        expected = {f"{base}/{p.relative_to(folder).as_posix()}": p for p in folder.rglob("*") if p.is_file()}
        require(sorted(item.filename for item in members) == sorted(expected), "Unexpected archive contents")
        for item in members:
            with archive.open(item) as stream:
                digest = hashlib.file_digest(stream, "sha256").hexdigest()
            require(digest == sha(expected[item.filename]), f"Wrong download for {item.filename}")
            if item.filename.endswith(".x86_64"):
                require((item.external_attr >> 16) & 0o111, "Steam Deck ZIP lost executable permission")
    print(f"PASS {folder.name} downloaded ZIP matched all {len(members)} files")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, default=DEFAULT)
    parser.add_argument("--github-zip", nargs=2, type=Path, metavar=("ZIP", "STAGED_FOLDER"))
    options = parser.parse_args()
    if options.github_zip:
        github_zip(*options.github_zip)
    else:
        build = options.build.resolve()
        check_limits()
        exports = export_files(build)
        check_staged(build / "private", exports)
        check_runtime(build, exports)
