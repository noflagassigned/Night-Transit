"""Build the 5.9 GitHub release ZIP from the verified private snapshot, offline."""
import hashlib
from argparse import ArgumentParser
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED, ZIP_STORED

from archive_edition import editions, validate
from package import sha, VERSION
from windows_update import inventory


def pack(base, destination):
    if sha(base / "SHA256.txt") != "6b83c66a5f7a1cae365119d875faf0de40c600e7cf820f981ca238c537d63094":
        raise ValueError("Unexpected 5.9 snapshot manifest")
    files = inventory(base)
    actual = {p.relative_to(base).as_posix() for p in base.rglob("*") if p.is_file()}
    if VERSION != '5.9' or len(files) != 97 or set(files) != actual:
        raise ValueError("Expected the clean extracted 5.9 snapshot")
    if any(p.is_symlink() for p in base.rglob("*")):
        raise ValueError("Links are forbidden")
    if {i for i in files if i.lower().endswith(".epub")} != set(editions()) | {"Books/The Light Above the Bakery.epub"}:
        raise ValueError("Unexpected book inventory")
    validate(base / "Books", editions())
    with ZipFile(base / "Runtime.zip") as rt:
        if rt.namelist() != ["NightTransit.exe"]:
            raise ValueError("Unexpected runtime payload")
        with rt.open("NightTransit.exe") as exe:
            digest = hashlib.file_digest(exe, "sha256").hexdigest()
        if digest not in (base / "Play Night Transit.cmd").read_text():
            raise ValueError("Runtime hash mismatch")
    prefix = "Night Transit 5.9/"
    destination.mkdir(parents=True, exist_ok=False)
    out = destination / "Night-Transit-5.9-Windows.zip"
    with ZipFile(out, "x", ZIP_DEFLATED, compresslevel=6) as archive:
        for name in sorted(files):
            source = base / name
            if source.suffix.lower() in {".md", ".txt", ".cmd", ".ps1", ".py"}:
                if "github.com/noflagassigned/" in source.read_text(encoding="utf8", errors="ignore").lower().replace("github.com/noflagassigned/night-transit", ""):
                    raise ValueError("Private repository link in " + name)
            compression = ZIP_STORED if name.endswith((".zip", ".epub")) else ZIP_DEFLATED
            archive.write(source, prefix + name, compress_type=compression)
    with ZipFile(out) as archive:
        if archive.namelist() != [prefix+n for n in sorted(files)]:
            raise ValueError("Wrong file list")
        for name, digest in files.items():
            with archive.open(prefix + name) as stream:
                if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                    raise ValueError("Bad archive member " + name)
    row = f"{sha(out)}  {out.name}"
    (destination / "SHA256.txt").write_text(row+"\n", encoding="ascii")
    print(row)


if __name__ == "__main__":
    cli = ArgumentParser(description=__doc__)
    cli.add_argument("snapshot", type=Path)
    cli.add_argument("destination", type=Path)
    args = cli.parse_args()
    pack(args.snapshot, args.destination)
