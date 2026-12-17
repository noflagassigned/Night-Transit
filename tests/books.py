"""Generate private test books in a new temporary directory. No personal shelf access."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
from sample_book import TITLE, make_book

with TemporaryDirectory(prefix="night-read-") as tmp:
    home = Path(tmp)
    books = home / "Books"
    books.mkdir()
    sample = ROOT / "project/sample" / (TITLE + ".epub")
    make_book(books / "one.epub")
    assert (books / "one.epub").read_bytes() == sample.read_bytes()
    shutil.copyfile(sample, books / "duplicate.EPUB")
    make_book(home / "novella.epub", [
        ("La città", "L’ultimo treno è partito. <em>È già tardi.</em>\n\nCaffè &amp; tè. <script>SKIPPED</script><style>SKIPPED</style>"),
        ("L’alba", "\n\n".join(f"Una tazza di tè per il viaggio. Paragrafo {i}." for i in range(1100)))
    ], title="Andata e ritorno", author="L. Rossi", language="es-MX")
    (books / "notes.txt").write_text("Ignore me.")
    (home / "bad.epub").write_bytes(b"not an epub")
    make_book(home / "unsafe.epub", extra={"../unsafe": "invalid path"})
    make_book(home / "fixed.epub", fixed=True)
    make_book(home / "protected.epub", extra={"META-INF/encryption.xml":
        '<encryption><CipherReference URI="OEBPS/Text/part-1.xhtml"/></encryption>'})
    make_book(home / "large.epub", [("Long", "A" * (4 * 1024 * 1024))])
    make_book(home / "broken.epub", [("Broken", "<em>mismatched</b>")])
    make_book(home / "empty.epub", [("", "<img src='cover.png'/>")])
    env = dict(os.environ, NIGHT_FIXTURES=str(home))
    run = subprocess.run(["godot", "--headless", "--path", str(ROOT / "game"), "--script", str(ROOT / "tests/epub_check.gd")],
                         env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=60)
    print(run.stdout)
    if run.returncode or "ERROR:" in run.stdout or "BOOK CHECK COMPLETE" not in run.stdout:
        sys.exit(1)
    assert (books / "one.epub").read_bytes() == sample.read_bytes()
    assert (home / "novella.epub").read_bytes() == (books / "novella.epub").read_bytes()
    assert not (home / "unsafe").exists()
    assert "Paragrafo" not in (home / "positions.json").read_text()
