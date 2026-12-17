"""Create self-contained private ZIPs from a completed offline export."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from export import DEFAULT, ROOT, TARGETS, sha

PACKAGES = ROOT.parent / "deliverables"
VERSION = re.search(r'^config/version="0\.(\d+\.\d+)"', (ROOT / "game/project.godot").read_text(), re.M)[1]
PREFIX = "Night-Transit-v" + VERSION
BRANCHES = {"linux": "steam-deck", "windows": "windows", "web": "web"}
DOCS = [ROOT / "PLAY.txt", ROOT / "LICENSE", ROOT / "NOTICE.md", ROOT / "ASSETS.md", ROOT / "CREDITS.txt", ROOT / "game/Godot-LICENSE.txt", ROOT / "game/Godot-COPYRIGHT.txt",
        ROOT / "game/NotoSerif-LICENSE.txt"]
# Explicit allowlist. Never walk or package a player's Books directory.
SAMPLE = {f"Books/{name}": ROOT / "project/sample" / name
          for name in ("The Light Above the Bakery.epub", "How to add books.txt")}
MIB = 1024 ** 2
# GitHub warns at 50 MiB. Keep a margin below its 100 MiB push block.
GIT_BUDGET = 90 * MIB
RELEASE_LIMIT = 2 * 1024 * MIB


def check_size(name, size, limit):
    if not 0 < size < limit:
        raise ValueError(f"{name} is {size} bytes, expected a nonempty file below {limit} bytes")
    if limit == GIT_BUDGET and size > 50 * MIB:
        print(f"GitHub large file warning expected for {name} ({size / MIB:.2f} MiB)")


def export_files(build):
    """Reject stale files and require identical packs across the selected exports."""
    inventory = json.loads((build / "export.json").read_text())
    if set(inventory) not in ({"windows"}, set(BRANCHES)):
        raise ValueError("Expected either a Windows build or all three targets")
    common = None
    outputs = {}
    for entry in TARGETS.values():
        path = build / entry
        folder = path.parent
        if folder.name not in inventory:
            continue
        files = {p.name: p for p in folder.iterdir()}
        if not {path.name, path.with_suffix(".pck").name} <= files.keys():
            raise ValueError(f"Incomplete build in {folder}")
        if folder.name == "web" and not {"index.js", "index.wasm"} <= files.keys():
            raise ValueError("Missing web engine")
        for name, p in files.items():
            if p.is_symlink() or not p.is_file() or not (name.startswith("index.") or name.startswith("NightTransit.")):
                raise ValueError(f"Unexpected build entry {p}")
        hashes = {name: sha(p) for name, p in files.items()}
        if hashes != inventory[folder.name]:
            raise ValueError(f"Export contents changed in {folder}")
        packs = {name: h for name, h in hashes.items() if name.startswith("index.") and name.endswith(".pck")}
        if set(packs)!={*(f"index.music-{i:02}.pck" for i in range(1,9)), *(f"index.art-{key}.pck" for key in ("cabin","scenery","weather"))}:
            raise ValueError("Incomplete or unexpected audio and art pack list")
        packs["core"] = hashes[path.with_suffix(".pck").name]
        if common is not None and common != packs:
            raise ValueError(f"Different resource packs in {folder}")
        common = packs
        outputs[folder.name] = files | {p.name: p for p in DOCS}
        if folder.name == "windows":
            folder_files = outputs["windows"]
            pack = Path(os.environ.get("NIGHT_TRANSLATOR_PACK", ROOT / "Translator"))
            for line in (ROOT / "project/translator.sha256").read_text().splitlines():
                digest, name = line.split()
                data = pack / name
                if data.is_symlink() or sha(data) != digest:
                    raise ValueError(f"Unexpected translation asset {name}")
                folder_files["Translator/" + name] = data
            folder_files["Set up translation.cmd"] = ROOT / "tools/translation.cmd"
            folder_files["Translator/translate.py"] = ROOT / "tools/translate.py"
            folder_files["Translator/setup_translation.py"] = ROOT / "tools/setup_translation.py"
            folder_files["Translator/Sources.md"] = ROOT / "project/TRANSLATOR.md"
            folder_files["Start phone pairing.cmd"] = ROOT / "tools/phone-pair.cmd"
            folder_files["Phone pairing.ps1"] = ROOT / "tools/phone-pair.ps1"
            folder_files["pairing_qr.py"] = ROOT / "tools/pairing_qr.py"
            folder_files["Set up narration.cmd"] = ROOT / "tools/narration.cmd"
            folder_files["Narrator/setup.py"] = ROOT / "tools/narrator_setup.py"
            folder_files["Narrator/speak.py"] = ROOT / "tools/speak.py"
            folder_files["Narrator/system_voice.ps1"] = ROOT / "tools/system_voice.ps1"
            folder_files["Narrator/Guide.md"] = ROOT / "project/NARRATION.md"
            folder_files["Phone pairing.md"] = ROOT / "project/PHONE_PAIRING.md"
        if folder.name != "web":
            outputs[folder.name]["Translator/hymt3.py"] = ROOT / "tools/hymt3.py"
            outputs[folder.name]["Translator/setup_hymt3.py"] = ROOT / "tools/setup_hymt3.py"
            outputs[folder.name]["Translator/Sources.md"] = ROOT / "project/TRANSLATOR.md"
            if folder.name == "windows":
                outputs[folder.name]["Set up Hy-MT3.cmd"] = ROOT / "tools/hymt3.cmd"
            else:
                outputs[folder.name]["Set up Hy-MT3.sh"] = ROOT / "tools/hymt3.sh"
            outputs[folder.name].update(SAMPLE)
            library = Path(os.environ.get("NIGHT_DICTIONARIES", ROOT/"Dictionaries"))
            for line in (ROOT/"project/dictionaries.sha256").read_text().splitlines():
                digest, name = line.split()
                # The public edition ships a shortened attribution page. Always
                # source the pinned builder copy from version control.
                data = ROOT/"project/DICTIONARIES.md" if name == "Sources.md" else library/name
                if data.is_symlink() or sha(data) != digest:
                    raise ValueError(f"Unexpected dictionary asset {name}")
                outputs[folder.name]["Dictionaries/"+name] = data
    return outputs


def add(archive, source, stamp=(1980, 1, 1, 0, 0, 0), name=None):
    # Stable ZIP metadata lets Git reuse a previously compressed runtime.
    info = ZipInfo(name or source.name, date_time=stamp)
    info.create_system = 3
    info.external_attr = (0o100755 if source.suffix == ".x86_64" else 0o100644) << 16
    info.compress_type = ZIP_DEFLATED
    info.file_size = source.stat().st_size
    with source.open("rb") as src, archive.open(info, "w") as dst:
        shutil.copyfileobj(src, dst, 1024 * 1024)


def verify(path, files):
    with ZipFile(path) as archive:
        if sorted(archive.namelist()) != sorted(files):
            raise ValueError(f"Unexpected ZIP contents in {path}")
        for name, source in files.items():
            with archive.open(name) as stream:
                if hashlib.file_digest(stream, "sha256").hexdigest() != sha(source):
                    raise ValueError(f"ZIP verification failed for {name}")
            if name.endswith(".x86_64") and not (archive.getinfo(name).external_attr >> 16) & 0o111:
                raise ValueError("Linux executable permission missing")


def package(path, files):
    with ZipFile(path, "x") as archive:
        for name in sorted(files):
            add(archive, files[name], name=name)
    check_size(path.name, path.stat().st_size, RELEASE_LIMIT)
    verify(path, files)
    print(f"{path}  {path.stat().st_size / MIB:.2f} MiB  {sha(path)}", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--build", type=Path, default=DEFAULT)
    parser.add_argument("--dest", type=Path, default=PACKAGES)
    parser.add_argument("platforms", nargs="*")
    args = parser.parse_args()
    inventory = export_files(args.build)
    args.dest.mkdir(exist_ok=True, parents=True)
    for platform in args.platforms or inventory:
        package(args.dest / f"{PREFIX}-{platform}.zip", inventory[platform])
