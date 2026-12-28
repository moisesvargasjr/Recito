#!/usr/bin/env python3
"""Write a tiny stand-in for jw.org's nwt_S.epub, for UI tests.

Same file structure as the real one, invented text, only the verses the UI
tests open. The real file must never be committed.

Usage: scripts/make-test-bible.py /tmp/test-bible.epub
"""
import sys
import zipfile

TEXT = ("Texto de prueba para ver el tamaño de la letra en la pantalla, escrito con el largo de un "
        "versículo normal para que nadie tenga que leerlo de cerca y se vea bien desde la mesa.")
# (book number, chapter, verses)
CHAPTERS = [(19, 37, [7]), (43, 3, range(1, 37)), (62, 3, range(1, 25)), (46, 13, range(1, 14)), (58, 11, [1])]


def page(chapter, verses):
    body = "".join(
        f'<p class="p1 sb"><span id="chapter{chapter}_verse{v}"></span><strong><sup>{v}</sup></strong> {TEXT}</p>'
        for v in verses)
    return f'<?xml version="1.0" encoding="utf-8"?><html xmlns="http://www.w3.org/1999/xhtml"><body>{body}</body></html>'


if len(sys.argv) != 2:
    sys.exit(__doc__)
with zipfile.ZipFile(sys.argv[1], "w", zipfile.ZIP_DEFLATED) as epub:
    epub.writestr("OEBPS/content.opf",
                  "<package><dc:title>Prueba (nwt-S)</dc:title><dc:language>es</dc:language></package>")
    for book, chapter, verses in CHAPTERS:
        name = f"book{book}.xhtml"
        epub.writestr(f"OEBPS/bibleversenav{book}_{chapter}.xhtml", f'<a href="{name}#chapter{chapter}_verse1">1</a>')
        epub.writestr(f"OEBPS/{name}", page(chapter, verses))
