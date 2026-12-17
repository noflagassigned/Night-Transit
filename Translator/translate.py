"""One private UTF-8 request, one response. No listener, shell or telemetry."""
import json
import os
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parent
MAX_TEXT = 6000
TOKEN_LIMIT = 112


def pieces(text, tokenizer):
    """Prefer sentences. Split oversized sentences on whitespace before encoding."""
    for part in re.split(r'(?<=[.!?])\s+(?=["“‘A-Z0-9])', text.strip()):
        while part:
            tokens = tokenizer.encode(part, out_type=str)
            if len(tokens) <= TOKEN_LIMIT:
                yield tokens, part
                break
            hi = min(len(part), 480)
            while len(tokenizer.encode(part[:hi])) > TOKEN_LIMIT:
                hi //= 2
            boundary = max(part.rfind(c, hi // 2, hi) for c in " ,;:")
            cut = boundary + 1 if boundary >= 0 else hi
            yield tokenizer.encode(part[:cut], out_type=str), part[:cut].strip()
            part = part[cut:].lstrip()


def translate(text):
    if not isinstance(text, str) or not text.strip() or len(text) > MAX_TEXT:
        raise ValueError("selection length")
    os.environ.update(OMP_NUM_THREADS="2", OPENBLAS_NUM_THREADS="1", KMP_BLOCKTIME="0")
    if os.name == "nt":
        import ctypes
        win = ctypes.windll.kernel32
        win.SetPriorityClass(win.GetCurrentProcess(), 0x4000)  # below normal
        dlls = os.add_dll_directory(str(ROOT / "ctranslate2"))
    else:
        os.nice(5)
    # The portable directory contains the CPU extension, no training or conversion stack.
    from ctranslate2._ext import Translator
    from sentencepiece import SentencePieceProcessor
    table = {}
    for row in (ROOT / "TSCharacters.txt").read_text("utf-8").splitlines():
        if row and not row.startswith("#"):
            han, forms = row.split("\t")
            table[ord(han)] = forms.split()[0]
    sp = SentencePieceProcessor(model_file=str(ROOT / "sentencepiece.model"))
    engine = Translator(str(ROOT / "model"), device="cpu", compute_type="int8",
                        inter_threads=1, intra_threads=2)
    paragraphs = []
    for line in text.splitlines():
        if not line.strip():
            continue
        segments = []
        for tokens, source in pieces(line, sp):
            result = engine.translate_batch([tokens], beam_size=4, max_input_length=0,
                                            max_decoding_length=256, no_repeat_ngram_size=5)[0]
            if len(result.hypotheses[0]) >= 256:
                raise ValueError("output limit")
            value = sp.decode(result.hypotheses[0]).replace("▁", " ").strip().translate(table)
            if not value:
                raise ValueError("empty result")
            value = re.sub(r"(?<=[\u3400-\u9fff]),\s*", "，", value)
            value = re.sub(r"(?<=[\u3400-\u9fff])\.$", "。", value)
            if source.endswith((".", "?", "!")) and value[-1] not in "。！？.!?…\"”":
                value += {".": "。", "?": "？", "!": "！"}[source[-1]]
            segments.append(value)
        paragraphs.append("".join(segments))
    return "\n".join(paragraphs)


def main(path):
    try:
        text = path.read_text("utf-8")
        path.unlink()
        result = {"translation": translate(text)}
    except Exception as error:
        # Exception messages may include a passage or local username.
        result = {"error": type(error).__name__}
    target = path.with_suffix(".reply")
    partial = path.with_suffix(".partial")
    partial.write_text(json.dumps(result, ensure_ascii=False), "utf-8")
    partial.replace(target)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
