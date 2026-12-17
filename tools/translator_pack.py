"""Prepare the offline English-Chinese model and portable Python, without wheels."""
from pathlib import Path
from zipfile import ZipFile
from hashlib import file_digest
from shutil import copyfile
import sys


def verify(path, expected):
    with path.open("rb") as f:
        if file_digest(f, "sha256").hexdigest() != expected:
            raise ValueError(f"Unexpected source {path.name}")


def prepare(src, dest):
    verify(src/"python.zip", "4acbed6dd1c744b0376e3b1cf57ce906f9dc9e95e68824584c8099a63025a3c3")
    verify(src/"argos.zip", "433e7c4f034d87fbe2353161e05f18646d7999452f801a4e1f0378522b9850ab")
    dest.mkdir()
    with ZipFile(src/"python.zip") as z:
        z.extractall(dest)
    with ZipFile(src/"argos.zip") as z:
        (dest/"model").mkdir()
        for name in ("sentencepiece.model", "model/config.json", "model/model.bin",
                     "model/shared_vocabulary.json", "README.md"):
            (dest/name).write_bytes(z.read("translate-en_zh-1_9/"+name))
    for name in ("Argos.txt", "CT2.txt", "SentencePiece.txt", "OpenCC.txt", "TSCharacters.txt"):
        copyfile(src/"licenses"/name, dest/name)


if __name__ == "__main__":
    prepare(Path(sys.argv[1]), Path(sys.argv[2]))
