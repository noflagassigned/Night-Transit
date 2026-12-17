"""Explicit public-model smoke test: no personal books, no external inference."""
import re
import tempfile
from pathlib import Path
from hymt3 import translate

cases = [
    ("The blue cup.", "杯"),
    ("The train moved through the village at night.", "车"),
    ("\"Good evening,\" she said, and opened the window.", "窗"),
    ("A lamp flickered above the empty platform.\n\nBeyond the glass, snow covered the trees.", "雪"),
    ("The door opened slowly. He heard footsteps in the hall. " * 5, "门"),
    ("* * *", "*"),
]
with tempfile.TemporaryDirectory() as folder:
    req = Path(folder) / "synthetic.req"
    for i, (source, expected) in enumerate(cases):
        req.write_text(source, "utf-8")
        value = translate(source, req)
        assert expected in value, f"Synthetic case {i+1} missing expected term"
        if i < len(cases)-1:
            assert re.search(r"[\u3400-\u9fff]", value), f"No Chinese in case {i+1}"
        assert "\x1b" not in value and "[33m" not in value
        print(f"PASS real Hy-MT3 synthetic case {i+1}", flush=True)
