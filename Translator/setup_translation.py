"""The game never runs this installer. Only fetch pinned wheels on explicit setup."""
import hashlib
import io
from pathlib import Path
import subprocess
import sys
import tempfile
from urllib.request import urlopen
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parent
WHEELS = [
    ("https://files.pythonhosted.org/packages/ec/4c/0ecd260233290bee4b2facec4d8e755e57d8781d68f276e1248433993c9f/ctranslate2-4.6.0-cp312-cp312-win_amd64.whl",
     "511cdf810a5bf6a2cec735799e5cd47966e63f8f7688fdee1b97fed621abda00",
     ["ctranslate2/_ext.cp312-win_amd64.pyd", "ctranslate2/ctranslate2.dll",
      "ctranslate2/libiomp5md.dll", "ctranslate2/cudnn64_9.dll"]),
    ("https://files.pythonhosted.org/packages/2d/81/92df5673c067148c2545b1bfe49adfd775bcc3a169a047f5a0e6575ddaca/sentencepiece-0.2.1-cp312-cp312-win_amd64.whl",
     "4cdc7c36234fda305e85c32949c5211faaf8dd886096c7cea289ddc12a2d02de",
     ["sentencepiece/__init__.py", "sentencepiece/_version.py", "sentencepiece/_sentencepiece.cp312-win_amd64.pyd"]),
]


def install(root):
    for url, expected, names in WHEELS:
        local = root / url.split("/")[-1]
        print("Checking", local.name, flush=True)
        if local.exists():
            data = local.read_bytes()
        else:
            with urlopen(url, timeout=90) as remote:
                data = remote.read(25 * 1024 * 1024)
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError("Download checksum failed. Nothing from this file was installed.")
        with ZipFile(io.BytesIO(data)) as wheel:
            for name in names:
                output = root / name
                output.parent.mkdir(exist_ok=True)
                temp = output.with_suffix(".partial")
                temp.write_bytes(wheel.read(name))
                temp.replace(output)



def restore_model(root):
    """Reassemble the two packaged parts before optional translation setup."""
    target = root / "model" / "model.bin"
    expected = "1a039114d9456b6528fabb65b455b6f156319634a0f984b1f6018f7737d67598"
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


def main():
    restore_model(ROOT)
    ready = ROOT / "ready.txt"
    ready.unlink(missing_ok=True)
    install(ROOT)
    print("Testing English to Chinese with a sample sentence ...", flush=True)
    with tempfile.TemporaryDirectory() as folder:
        request = Path(folder) / "sample.req"
        request.write_text("The blue cup", "utf-8")
        subprocess.run([sys.executable, "-B", "-S", str(ROOT / "translate.py"), str(request)],
                       check=True, timeout=60)
        response = request.with_suffix(".reply").read_text("utf-8")
        if "杯" not in response:
            raise RuntimeError("Translator check failed. Check the Microsoft Visual C++ x64 runtime. " + response[:100])
    ready.write_text("English to Simplified Chinese, verified locally.\n", "utf-8")
    print("Ready. Open an English book and hold A over a word, or drag across text.")


if __name__ == "__main__":
    main()
