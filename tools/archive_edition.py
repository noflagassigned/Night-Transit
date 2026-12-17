"""Stage the five-book Windows edition privately from a clean export."""
from argparse import ArgumentParser
from pathlib import Path
import re
import shutil
from tempfile import TemporaryDirectory

from downloads import build, check_folder, manifest
from package import PREFIX, ROOT, export_files, sha


def editions():
    text = (ROOT / "game/reading/archive.gd").read_text(encoding="utf8")
    rows = re.findall(r'^    "([a-f0-9]{64})":"([\w ]+\.epub)",$', text, re.M)
    names = {"Books/" + name: digest for digest, name in rows}
    if len(names) != 5 or len(set(names.values())) != 5 or len(rows) != 5:
        raise ValueError("Expected exactly five different approved editions")
    return names


def validate(folder, approved):
    for name, digest in approved.items():
        source = folder / Path(name).name
        if source.is_symlink() or sha(source) != digest:
            raise ValueError("Unapproved or changed edition: " + name)


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("export", type=Path)
    parser.add_argument("books", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    dest = args.destination.resolve()
    if dest.exists() or dest.is_relative_to(ROOT) or dest.is_relative_to(args.books.resolve()):
        raise ValueError("Choose a new directory outside the source and library")
    titles = editions()
    validate(args.books, titles)
    files = export_files(args.export)["windows"]
    docs = ROOT / "project/publishing"
    dest.parent.mkdir(exist_ok=True, parents=True)
    with TemporaryDirectory(dir=dest.parent) as temp:
        stage = Path(temp) / "windows"
        # Rebuild from allowlisted files. Never copy a live installation.
        build("windows", stage, files, args.export / "archives", {})
        (stage / "SHA256.txt").unlink()  # Rebuilt after the public guide and books are added.
        for name in titles:
            shutil.copyfile(args.books / Path(name).name, stage / name)
        validate(stage / "Books", titles)
        for name in ("README.md", "CREDITS.txt"):
            shutil.copyfile(docs / name, stage / name)
        sources = stage / "Dictionaries/Sources.md"
        note = sources.read_text(encoding="utf8").split("For development place")[0]
        sources.write_text(note.replace(" Source snapshots accessed for the private 5.3 build.", "").rstrip()+"\n", encoding="utf8")
        expected = (set(files) - {"NightTransit.exe"}) | set(titles) | {
            "README.md", "CREDITS.txt", "Runtime.zip", "Play Night Transit.cmd"}
        actual = {p.relative_to(stage).as_posix() for p in stage.rglob("*") if p.is_file()}
        if actual != expected:
            raise ValueError(f"Unexpected inventory: {actual ^ expected}")
        for name in actual:
            path = stage / name
            if path.suffix in (".txt", ".md", ".cmd", ".ps1", ".py"):
                if b"github.com/noflagassigned/" in path.read_bytes().lower().replace(b"github.com/noflagassigned/night-transit", b""):
                    raise ValueError("Private repository link in " + name)
        manifest(stage)
        check_folder(stage)
        stage.rename(dest)
    print("PASS", PREFIX, "collection verified and staged privately", len(expected)+1, "files")


if __name__ == "__main__":
    main()
