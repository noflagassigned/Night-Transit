"""Stage only the hash-pinned language files from an extracted public v5.9 ZIP."""
from argparse import ArgumentParser
from pathlib import Path
import hashlib
import shutil
import tempfile

ROOT = Path(__file__).resolve().parents[1]


def prepare(source, output):
    staging = []
    for folder in ("Dictionaries", "Translator"):
        inventory = ROOT / "project" / (folder.lower() + ".sha256")
        for line in inventory.read_text(encoding="utf8").splitlines():
            digest, filename = line.split("  ", 1)
            relative = Path(folder) / filename
            if relative.is_absolute() or ".." in relative.parts:
                raise ValueError("Invalid inventory entry")
            path = source / relative
            parts = [path]
            if relative.as_posix() == "Dictionaries/Sources.md":
                parts = [ROOT / "project/DICTIONARIES.md"]
            if relative.as_posix() == "Translator/model/model.bin" and not path.exists():
                parts = [path.with_name(path.name + suffix) for suffix in (".01", ".02")]
            staging.append((relative, parts, digest))

    output = output.resolve()
    if output.exists():
        raise FileExistsError("Choose a new directory for the verified assets")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as scratch:
        staged = Path(scratch) / "verified"
        for relative, parts, digest in staging:
            target = staged / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("xb") as dest:
                for path in parts:
                    if path.is_symlink() or not path.is_file():
                        raise ValueError(f"Missing or unsafe input {path}")
                    with path.open("rb") as src:
                        shutil.copyfileobj(src, dest)
            with target.open("rb") as item:
                if hashlib.file_digest(item, "sha256").hexdigest() != digest:
                    raise ValueError(f"Checksum failed for {relative}")
        staged.rename(output)
    print(f"Verified {len(staging)} language files in {output}")


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path, help="Extracted folder containing Dictionaries and Translator")
    parser.add_argument("output", type=Path, help="New directory outside the checkout")
    args = parser.parse_args()
    prepare(args.release, args.output)
