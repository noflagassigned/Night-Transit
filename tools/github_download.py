"""Stage the separate public Windows download branch without any live user files."""
import argparse
from pathlib import Path
import shutil

from downloads import manifest
from package import sha
from windows_update import inventory
from archive_edition import editions, validate

SNAPSHOT = "6b83c66a5f7a1cae365119d875faf0de40c600e7cf820f981ca238c537d63094"
MODEL = "1a039114d9456b6528fabb65b455b6f156319634a0f984b1f6018f7737d67598"
JOIN = '''
def restore_model(root):
    """Reassemble the two packaged parts before optional translation setup."""
    target = root / "model" / "model.bin"
    expected = "@MODEL@"
    if target.exists():
        with target.open("rb") as src:
            if hashlib.file_digest(src, "sha256").hexdigest() == expected:
                return
        raise ValueError("Translation model has changed. Restore a fresh game copy.")
    print("Checking the bundled translation model ...", flush=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as scratch:
        temp = Path(scratch) / target.name
        digest = hashlib.sha256()
        with temp.open("xb") as dst:
            for suffix in (".01", ".02"):
                with target.with_name(target.name + suffix).open("rb") as source:
                    while block := source.read(1024 * 1024):
                        digest.update(block)
                        dst.write(block)
        if digest.hexdigest() != expected:
            raise ValueError("Translation model parts are damaged. Extract a fresh copy.")
        temp.replace(target)

'''


def stage(src, out):
    if sha(src / "SHA256.txt") != SNAPSHOT:
        raise ValueError("Unapproved snapshot")
    files = inventory(src)
    validate(src / "Books", editions())
    part = "Translator/model/model.bin"
    if files[part] != MODEL or len(files) != 97:
        raise ValueError("Incorrect model or inventory")
    out.mkdir()
    for name in files:
        if name in (part, "SHA256.txt"):
            continue
        path = out / name
        path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src / name, path)
    with (src / part).open("rb") as data:
        (out / (part + ".01")).write_bytes(data.read(40 * 1024 * 1024))
        (out / (part + ".02")).write_bytes(data.read())
    script = out / "Translator/setup_translation.py"
    text = script.read_text(encoding="utf8").replace("def main():", JOIN.replace("@MODEL@", MODEL) + "\ndef main():\n    restore_model(ROOT)")
    script.write_text(text, encoding="utf8")
    with (out / "Translator/Sources.md").open("a", encoding="utf8") as notes:
        notes.write("\n\n## Windows download\n\nKeep model.bin.01 and model.bin.02 together. Set up translation.cmd automatically joins the parts and checks the original model before installing the optional runtime. Allow another 80 MiB of free space for the restored model. The game and reader work without translation setup.\n")
    manifest(out)
    new = inventory(out)
    allowed = {part, "SHA256.txt", "Translator/Sources.md", "Translator/setup_translation.py"}
    if len(new) != 98 or any(files[k] != new[k] for k in files if k not in allowed):
        raise ValueError("Unexpected packaging change")
    print("Verified 98 files", new["SHA256.txt"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("dest", type=Path)
    args = parser.parse_args()
    stage(args.source, args.dest)
