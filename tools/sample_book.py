"""Build the original reading sample and the small fixtures used by tests."""
import json
from html import escape
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

TITLE = "The Light Above the Bakery"
STORY = json.loads((Path(__file__).resolve().parents[1] / "project/sample/bakery.json").read_text(encoding="utf8"))


def make_book(path, chapters=STORY, title=TITLE, author="Night Transit", extra=None, fixed=False, language="en"):
    # Deliberately reverse the filenames. Only the spine gives the right order.
    with ZipFile(path, "w") as archive:
        def add(name, text, compress=True):
            data = ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            data.compress_type = ZIP_DEFLATED if compress else 0
            archive.writestr(data, text.encode("utf-8"))
        add("mimetype", "application/epub+zip", False)
        add("META-INF/container.xml", """<?xml version="1.0" encoding="utf-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
<rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>""")
        items, spine, toc = [], [], []
        for i, (heading, text) in enumerate(chapters):
            filename = f"Text/part-{len(chapters)-i}.xhtml"
            items.append(f'<item id="p{i}" href="{filename}" media-type="application/xhtml+xml"/>')
            spine.append(f'<itemref idref="p{i}"/>')
            toc.append(f'<li><a href="{filename}">{escape(heading)}</a></li>')
            body = "".join(f"<p>{para}</p>" for para in text.split("\n\n"))
            add("OEBPS/" + filename, f"""<?xml version="1.0" encoding="utf-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="en"><head><title>{escape(heading)}</title></head>
<body><h1>{escape(heading)}</h1>{body}</body></html>""")
        add("OEBPS/toc.xhtml", f"""<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><head><title>Contents</title></head>
<body><nav epub:type="toc"><h1>Contents</h1><ol>{''.join(toc)}</ol></nav></body></html>""")
        layout = '<meta property="rendition:layout">pre-paginated</meta>' if fixed else ""
        add("OEBPS/content.opf", f"""<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
<metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="uid">urn:uuid:bc4677d6-37b6-4a85-8711-7ff0eb2e8afd</dc:identifier>
<dc:title>{escape(title)}</dc:title><dc:creator>{escape(author)}</dc:creator><dc:language>{escape(language)}</dc:language>
<meta property="dcterms:modified">2026-12-14T00:00:00Z</meta>{layout}</metadata>
<manifest><item id="nav" href="toc.xhtml" media-type="application/xhtml+xml" properties="nav"/>{''.join(items)}</manifest>
<spine>{''.join(spine)}</spine></package>""")
        for name, text in (extra or {}).items():
            add(name, text)


if __name__ == "__main__":
    make_book(Path(__file__).resolve().parents[1] / "project/sample" / (TITLE + ".epub"))
