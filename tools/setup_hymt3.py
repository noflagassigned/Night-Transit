"""Explicit optional installation; downloads only the pinned public model."""
import hashlib
from pathlib import Path
import shutil
import sys
import tempfile
import os
import platform
import tarfile
from zipfile import ZipFile
from urllib.request import urlopen

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hymt3 import DIGEST, MODEL, RUNTIME, ROOT, translate

URL = ("https://huggingface.co/tencent/Hy-MT3-1.8B-GGUF/resolve/"
       "main/Hy-MT3-1.8B-Q4_K_M.gguf")
READY = ROOT / "hymt3.ready"
MAX_DOWNLOAD = 1500 * 1000 * 1000
RUNTIME_RELEASE = "b13299"
RUNTIME_ASSETS = {
    "nt": ("llama-b13299-bin-win-cpu-x64.zip",
           "8dddc4fa5ad66cb9e06d2f5115a8d93b795f2fbb1504bbf0668bdf15ae6d6a3f"),
    "posix": ("llama-b13299-bin-ubuntu-x64.tar.gz",
              "0ed54b197d01da3864c8d8f015d7f4dd9860d4d4de08fbbf2f40d101c5cd0f22"),
}
RUNTIME_READY = ROOT / "llama" / "night-runtime.sha256"


def download(url, target, limit):
    with urlopen(url, timeout=90) as src, target.open("wb") as dst:
        total = 0
        announced = 0
        while chunk := src.read(1024 * 1024):
            total += len(chunk)
            if total > limit:
                raise ValueError("Unexpected download size")
            dst.write(chunk)
            if total - announced >= 64 * 1024 * 1024:
                print(f"{total // (1024 * 1024)} MiB downloaded", flush=True)
                announced = total


def install_runtime():
    if platform.machine().lower() not in ("amd64", "x86_64"):
        raise RuntimeError("Only x64 is supported by this installer.")
    name, expected = RUNTIME_ASSETS[os.name]
    if RUNTIME.is_file() and RUNTIME_READY.is_file() and RUNTIME_READY.read_text("ascii").strip() == expected:
        return
    url = f"https://github.com/ggml-org/llama.cpp/releases/download/{RUNTIME_RELEASE}/{name}"
    with tempfile.TemporaryDirectory(dir=ROOT) as folder:
        archive = Path(folder) / name
        local = ROOT / name
        if local.is_file():
            shutil.copyfile(local, archive)
        else:
            print("Downloading the pinned CPU inference runtime...", flush=True)
            download(url, archive, 100 * 1024 * 1024)
        if digest(archive) != expected:
            raise ValueError("Runtime checksum mismatch")
        stage = Path(folder) / "runtime"
        stage.mkdir()
        # Flatten only regular release files; never extract archive paths or links.
        # Linux release symlinks are recreated as copies of regular archive members.
        seen = set()
        def write(name, stream, size):
            basename = Path(name).name
            if not basename or basename in seen or size > 300 * 1024 * 1024:
                raise ValueError("Unexpected runtime archive member")
            seen.add(basename)
            target = stage / basename
            with target.open("wb") as out:
                shutil.copyfileobj(stream, out)
            if os.name != "nt":
                target.chmod(0o755)
        if os.name == "nt":
            with ZipFile(archive) as z:
                for item in z.infolist():
                    if not item.is_dir():
                        with z.open(item) as stream:
                            write(item.filename, stream, item.file_size)
        else:
            with tarfile.open(archive, "r:gz") as t:
                links = []
                for item in t:
                    if item.isfile():
                        with t.extractfile(item) as stream:
                            write(item.name, stream, item.size)
                    elif item.issym() or item.islnk():
                        links.append((Path(item.name).name, Path(item.linkname).name))
                while links:
                    pending = []
                    for name, target in links:
                        if (stage / target).is_file() and name not in seen:
                            shutil.copyfile(stage / target, stage / name)
                            (stage / name).chmod(0o755)
                            seen.add(name)
                        else:
                            pending.append((name, target))
                    if len(pending) == len(links):
                        raise ValueError("Unresolved runtime links")
                    links = pending
        if not (stage / RUNTIME.name).is_file():
            raise RuntimeError("Pinned archive does not contain llama-completion.")
        RUNTIME.parent.mkdir(exist_ok=True)
        for item in stage.iterdir():
            shutil.copy2(item, RUNTIME.parent / item.name)
        RUNTIME_READY.write_text(expected + "\n", "ascii")


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def install():
    READY.unlink(missing_ok=True)
    install_runtime()
    if not MODEL.is_file() or digest(MODEL) != DIGEST:
        if shutil.disk_usage(ROOT).free < MAX_DOWNLOAD:
            raise RuntimeError("At least 1.5 GB free disk space is required.")
        partial = MODEL.with_suffix(".download")
        try:
            print("Downloading the optional 1.35 GB model...", flush=True)
            download(URL, partial, MAX_DOWNLOAD)
            if digest(partial) != DIGEST:
                raise ValueError("Model checksum mismatch")
            partial.replace(MODEL)
        finally:
            partial.unlink(missing_ok=True)
    print("Checking local inference...", flush=True)
    with tempfile.TemporaryDirectory(dir=ROOT) as folder:
        request = Path(folder) / "test.req"
        request.write_text("The blue cup", "utf-8")
        if "杯" not in translate("The blue cup", request):
            raise RuntimeError("Translation smoke test failed.")
    READY.write_text(DIGEST + "\n", "ascii")
    print("Hy-MT3 is ready. Restart the game and open a translation.")


if __name__ == "__main__":
    try:
        install()
    except Exception as exc:
        print("Setup failed:", exc, file=sys.stderr)
        sys.exit(1)
