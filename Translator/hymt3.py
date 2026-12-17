"""Optional local Hy-MT3 worker. One request, no network or shell."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parent
MODEL = ROOT / "Hy-MT3-1.8B-Q4_K_M.gguf"
RUNTIME = ROOT / "llama" / ("llama-completion.exe" if os.name == "nt" else "llama-completion")
DIGEST = "bae6e591103654ff43ef0de7d1492f6e6df1f955505f6bb2cc52e86fc399a942"
MAX_TEXT = 1800
TIMEOUT = 150


def clean_output(value):
    # Strip ANSI CSI/OSC sequences before removing control bytes. Some Windows
    # terminal wrappers leave the printable SGR suffix without its ESC prefix.
    value = re.sub(r'\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)', '', value)
    value = re.sub(r'(?:\x1b\[|\x9b)[0-?]*[ -/]*[@-~]', '', value)
    value = re.sub(r'\[(?:[0-9]{1,3};)*[0-9]{0,3}m', '', value)
    value = value.replace('\r\n', '\n').replace('\r', '\n')
    return re.sub(r'[\x00-\x08\x0b\x0c\x0e-\x1f\x7f-\x9f]', '', value).strip()


def prompt_for(text):
    if not text.strip() or len(text) > MAX_TEXT:
        raise ValueError("selection length")
    return (
        "Translate the following text into Simplified Chinese. "
        "Note that you should only output the translated result without any additional explanation:\n\n" + text
    )


class EmptyOutputError(ValueError):
    pass


class NonChineseOutputError(ValueError):
    pass


class PromptEchoError(ValueError):
    pass


def validate_output(value, prompt):
    value = clean_output(value)
    if not value:
        raise EmptyOutputError("empty generation")
    if prompt in value or value.startswith(prompt.split("\n\n", 1)[0]):
        raise PromptEchoError("prompt echoed")
    if not re.search(r"[\u3400-\u9fff\U00020000-\U000323af]", value):
        raise NonChineseOutputError("no Chinese characters")
    return value


def translate(text, request):
    prompt = prompt_for(text)
    # A page can end in a number, punctuation or a decorative divider.
    if not any(ch.isalpha() for ch in text):
        return clean_output(text)
    if not MODEL.is_file() or not RUNTIME.is_file():
        raise FileNotFoundError("model or runtime")
    env = {k: v for k, v in os.environ.items() if not k.startswith("LLAMA_ARG_")}
    env["OMP_NUM_THREADS"] = "2"
    env["NO_COLOR"] = "1"
    env["TERM"] = "dumb"
    if os.name != "nt":
        env["LD_LIBRARY_PATH"] = str(RUNTIME.parent) + (
            os.pathsep + env["LD_LIBRARY_PATH"] if env.get("LD_LIBRARY_PATH") else ""
        )
    flags = (subprocess.CREATE_NO_WINDOW | subprocess.BELOW_NORMAL_PRIORITY_CLASS
             if os.name == "nt" else 0)
    with tempfile.TemporaryDirectory(prefix="night-hymt3-", dir=request.parent) as folder:
        prompt_file = Path(folder) / "prompt.txt"
        output = Path(folder) / "output.txt"
        prompt_file.write_text(prompt, encoding="utf-8")
        args = [str(RUNTIME), "-m", str(MODEL), "-f", str(prompt_file),
                "--jinja", "--conversation", "-st", "--no-display-prompt", "--simple-io", "--color", "off",
                "--verbosity", "0", "-ngl", "0", "-t", "2", "-tb", "2",
                "-c", "8192", "-n", "2048", "--temp", "0.7", "--top-p", "0.6",
                "--top-k", "20", "--repeat-penalty", "1.05"]
        with output.open("wb") as out:
            proc = subprocess.Popen(args, cwd=RUNTIME.parent, env=env,
                                    stdin=subprocess.DEVNULL, stdout=out,
                                    stderr=subprocess.DEVNULL, creationflags=flags)
            try:
                deadline = time.monotonic() + TIMEOUT
                while proc.poll() is None:
                    if not request.is_file():
                        raise InterruptedError("cancelled")
                    if time.monotonic() >= deadline:
                        raise TimeoutError("translation timeout")
                    time.sleep(0.15)
                if proc.returncode:
                    raise RuntimeError("inference failed")
            finally:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait()
        return validate_output(output.read_text("utf-8"), prompt)


def main(request):
    reply = request.with_suffix(".reply")
    partial = request.with_suffix(".partial")
    try:
        if os.name != "nt":
            os.nice(5)
        result = {"translation": translate(request.read_text("utf-8"), request)}
    except Exception as exc:
        result = {"error": type(exc).__name__}
    try:
        if request.is_file():
            partial.write_text(json.dumps(result, ensure_ascii=False), "utf-8")
            if request.is_file():
                partial.replace(reply)
    finally:
        partial.unlink(missing_ok=True)


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
