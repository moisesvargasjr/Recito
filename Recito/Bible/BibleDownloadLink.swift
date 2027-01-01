//
//  BibleDownloadLink.swift
//  Recito
//
//  Where to download the Spanish Bible EPUB. The file's address changes with
//  each revision, so the current one is looked up in jw.org's download listing.
//

import Foundation

nonisolated enum BibleDownloadLink {
    /// Used when the lookup fails: the Bible's page, which offers downloads.
    static let page = URL(string: "https://www.jw.org/es/biblioteca/biblia/nwt/libros/")!
    static let listing = URL(
        string: "https://b.jw-cdn.org/apis/pub-media/GETPUBMEDIALINKS?output=json&pub=nwt&langwritten=S&fileformat=EPUB&alllangs=0"
    )!

    private struct Listing: Decodable {
        struct Item: Decodable {
            struct File: Decodable { let url: URL }
            let file: File
        }
        let files: [String: [String: [Item]]]
    }

    static func current(session: URLSession = .shared) async -> URL {
        var request = URLRequest(url: listing)
        request.timeoutInterval = 8
        guard let (data, _) = try? await session.data(for: request) else { return page }
        return fileURL(in: data) ?? page
    }

    /// The EPUB's address, only if it is really on jw.org's servers.
    static func fileURL(in data: Data) -> URL? {
        guard let listing = try? JSONDecoder().decode(Listing.self, from: data),
              let url = listing.files["S"]?["EPUB"]?.first?.file.url,
              url.pathExtension.lowercased() == "epub",
              ScriptureWebPolicy.decision(for: url, isMainFrame: true, isUserInitiated: true) == .allow
        else { return nil }
        return url
    }
}
