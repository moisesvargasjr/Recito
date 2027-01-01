//
//  BibleFixture.swift
//  RecitoTests
//
//  Builds a tiny EPUB with the same structure as jw.org's Bible file and made-up
//  text, so the real file never has to live in the repository.
//

import Compression
import Foundation

enum BibleFixture {
    static func epub(language: String = "es", package: String = "Prueba (nwt-S)", deflated: Bool = true) -> Data {
        zip([
            ("OEBPS/content.opf", "<package><dc:title>\(package)</dc:title><dc:language>\(language)</dc:language></package>"),
            ("OEBPS/bibleversenav43_3.xhtml", "<a href=\"css/x.css\"/><a href=\"john-3.xhtml#chapter3_verse1\">1</a>"),
            ("OEBPS/john-3.xhtml", johnThree),
            ("OEBPS/bibleversenav19_119.xhtml", "<a href=\"psalm.xhtml#chapter119_verse8\">8</a>"),
            ("OEBPS/psalm.xhtml", psalm),
        ], deflated: deflated)
    }

    static let johnThree = """
    <?xml version="1.0" encoding="utf-8"?>
    <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops"><body>
    <p class="w_navigation w_biblebookname"><a href="x">Libro</a> 3</p>
    <p class="p1 sb"><span id="chapter3"></span><span id="chapter3_verse1"></span><span class="w_ch"><strong>3</strong> </span>Un hombre \
    <span class="pageNum"></span>llegó.<a epub:type="noteref" href="#f1">*</a> <span id="chapter3_verse2"></span><strong><sup>2</sup></strong> Habló así:</p>
    <p class="p2 sb">“Ñandú y pingüino”.<span id="chapter3_verse3"></span><strong><sup>3</sup></strong> <a epub:type="noteref" href="#f2">*</a> \
    <span id="chapter3_verse4"></span><strong><sup>4</sup></strong> Fin.</p>
    <p class="p3 sd">(Nota final).</p>
    <div class="groupFootnote"><aside><p>Lit. “otra cosa”.</p></aside></div></body></html>
    """

    static let psalm = """
    <?xml version="1.0" encoding="utf-8"?>
    <html xmlns="http://www.w3.org/1999/xhtml"><body>
    <p class="p1 sw">Encabezado.</p>
    <p class="p2 sl"><span id="chapter119_verse8"></span><strong><sup>8</sup></strong> Primera línea,</p><p class="p2 sz">segunda línea.</p>
    <p class="p3 ss">ב <em>[bet]</em></p>
    <p class="p4 sl"><span id="chapter119_verse9"></span><strong><sup>9</sup></strong> Otra <em>más</em>.</p></body></html>
    """

    static func zip(_ files: [(String, String)], deflated: Bool) -> Data {
        var body = Data(), directory = Data()
        for (name, text) in files {
            let raw = Data(text.utf8), packed = deflated ? deflate(raw) : raw
            let offset = body.count
            let shared = le(20, 2) + le(0, 2) + le(deflated ? 8 : 0, 2) + le(0, 4) + le(0, 4)
                + le(packed.count, 4) + le(raw.count, 4) + le(name.utf8.count, 2) + le(0, 2)
            body += le(0x0403_4b50, 4) + shared + Data(name.utf8) + packed
            directory += le(0x0201_4b50, 4) + le(20, 2) + shared + le(0, 2) + le(0, 2) + le(0, 2) + le(0, 4)
                + le(offset, 4) + Data(name.utf8)
        }
        return body + directory + le(0x0605_4b50, 4) + le(0, 4) + le(files.count, 2) + le(files.count, 2)
            + le(directory.count, 4) + le(body.count, 4) + le(0, 2)
    }

    private static func le(_ value: Int, _ bytes: Int) -> Data {
        Data((0..<bytes).map { UInt8(truncatingIfNeeded: value >> (8 * $0)) })
    }

    private static func deflate(_ raw: Data) -> Data {
        var output = [UInt8](repeating: 0, count: raw.count + 1024)
        let count = compression_encode_buffer(&output, output.count, [UInt8](raw), raw.count, nil, COMPRESSION_ZLIB)
        return Data(output.prefix(count))
    }
}
