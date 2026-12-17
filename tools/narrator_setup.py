"""Explicit, hash-pinned, per-game installation. No pip or administrator rights."""
import hashlib
import shutil
import subprocess
import sys
import tarfile
import tempfile
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PYPI = "https://files.pythonhosted.org/packages/"
MODEL = "kokoro-int8-multi-lang-v1_0"
FILES = [
    (PYPI+"24/af/33e9dcaa527bbc0c2526959713626607a46da2d7b19871b7773d8607d356/sherpa_onnx-1.13.8-cp312-cp312-win_amd64.whl",
     "566e49ad3fb2aa8ceb723a52f9809aa6c2ee0a5eb3b0946c3fd2374af807a5c6"),
    (PYPI+"94/38/64356ad97f68fffcf01fe7545407ad18a2ea86c1ffae5b0950f7fac73638/sherpa_onnx_core-1.13.8-py3-none-win_amd64.whl",
     "5579e80196d516e6dae23c8f629292ce3142ab8869925d32b94612fd86f93733"),
    ("https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/"+MODEL+".tar.bz2",
     "72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653")
]

def prepare(folder):
    for url, digest in FILES:
        name = url.split("/")[-1]
        print("Checking", name, flush=True)
        path = ROOT/name
        if not path.is_file():
            path = folder/name
            with urllib.request.urlopen(url, timeout=120) as src, path.open("xb") as dest:
                shutil.copyfileobj(src, dest)
        with path.open("rb") as f:
            if hashlib.file_digest(f,"sha256").hexdigest()!=digest:
                raise ValueError("Unexpected checksum for "+name)
        if name.endswith(".whl"):
            with zipfile.ZipFile(path) as wheel:
                for item in wheel.namelist():
                    if item.startswith("sherpa_onnx/") or ".dist-info/" in item:
                        wheel.extract(item,folder)
        else:
            with tarfile.open(path) as archive:
                archive.extractall(folder,filter="data")
        if path.parent==folder:
            path.unlink()

if __name__=="__main__":
    with tempfile.TemporaryDirectory(dir=ROOT) as temp:
        stage = Path(temp)
        prepare(stage)
        print("Checking speech on a sample sentence ...",flush=True)
        subprocess.run([sys.executable,"-I","-B","-S",str(ROOT/"speak.py"),"--check",str(stage)],check=True,timeout=120)
        dest = ROOT/"kokoro-v1"
        backup = stage/"previous"
        if dest.exists():
            dest.rename(backup)
        try:
            # Keep the previous install until all new files have been verified.
            dest.mkdir()
            for item in stage.iterdir():
                if item!=backup:
                    item.rename(dest/item.name)
        except OSError:
            if dest.exists():
                dest.rename(stage/"incomplete")
            if backup.exists():
                backup.rename(dest)
            raise
        (ROOT/"ready.txt").write_text(FILES[-1][1],"ascii")
    print("Ready. Open a book and choose Read aloud or press N.")
