"""Stage a Godot export. The packs, manifest and filters never touch the source."""
from pathlib import Path
import hashlib
import json
import shutil
import subprocess
import argparse
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT = ROOT.parent / "build-v59"
TARGETS = {"Linux": "linux/NightTransit.x86_64", "Windows": "windows/NightTransit.exe",
           "Web": "web/index.html"}


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def web_start(html, packs):
    # Use Godot's supported JS preloader to place packs in the virtual filesystem
    # before the main scene runs. Fail on a changed shell instead of shipping it.
    text = html.read_text()
    start = "engine.startGame({"
    if text.count(start) != 1:
        raise ValueError("Review the new Godot web template before packaging")
    files = json.dumps([f.name for f in packs])
    wrapper = f"""const startWithMusic = async options => {{
            const packs = {files};
            await Promise.all(packs.map(file => engine.preloadFile(file, '/' + file)));
            return engine.startGame(options);
        }};
        startWithMusic({{"""
    html.write_text(text.replace(start, wrapper))


def export(out, windows_only=False):
    if out.is_relative_to(ROOT):
        raise ValueError("Use a separate build directory outside the source checkout")
    out.mkdir(parents=True, exist_ok=True)
    manifest = out / "export.json"
    if manifest.exists():
        raise FileExistsError("Export to a new directory to preserve the completed build")
    inventory = {}
    with tempfile.TemporaryDirectory(dir=out) as temp:
        stage = Path(temp) / "game"
        shutil.copytree(ROOT / "game", stage, ignore=shutil.ignore_patterns(".godot", "Books", "*.epub", "*.EPUB"))
        (stage / ".distribution-stage").touch()
        godot = ["godot", "--headless", "--path", str(stage)]
        subprocess.run(godot + ["--import"], check=True)
        subprocess.run(godot + ["--script", str(ROOT / "tools/music_packs.gd")], check=True)
        packs = sorted(stage.parent.glob("index.*-*.pck"))
        if not packs:
            raise ValueError("No resource packs")
        for target, name in TARGETS.items():
            if windows_only and target != "Windows":
                continue
            path = out / name
            path.parent.mkdir()
            subprocess.run(godot + ["--export-release", target, str(path)], check=True)
            for pack in packs:
                shutil.copyfile(pack, path.parent / pack.name)
            if target == "Web":
                web_start(path, packs)
            inventory[path.parent.name] = {f.name: sha(f) for f in sorted(path.parent.iterdir())}
            print(target, "core bytes", path.with_suffix(".pck").stat().st_size, flush=True)
    manifest.write_text(json.dumps(inventory, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", nargs="?", type=Path, default=DEFAULT)
    parser.add_argument("--windows", action="store_true", help="Build only the Windows game")
    args = parser.parse_args()
    export(args.out.resolve(), args.windows)
