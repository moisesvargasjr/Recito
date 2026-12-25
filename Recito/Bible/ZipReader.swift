//
//  ZipReader.swift
//  Recito
//
//  Just enough ZIP to read an EPUB: finds entries by name and inflates them in
//  memory. Nothing is unpacked to disk. The file comes from outside the app, so
//  every offset and size is checked before use.
//

import Compression
import Foundation

nonisolated struct ZipReader {
    enum ZipError: Error { case notAZip, damaged, unsupported }

    private struct Entry {
        let method: Int
        let compressedSize: Int
        let size: Int
        let headerOffset: Int
    }

    /// No text file in the Bible comes close to this.
    static let maxEntrySize = 8 * 1024 * 1024

    private let data: Data
    private let entries: [String: Entry]

    init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url, options: .mappedIfSafe))
    }

    init(data: Data) throws {
        self.data = data
        entries = try Self.directory(of: data)
    }

    func contains(_ name: String) -> Bool { entries[name] != nil }

    func text(_ name: String) throws -> String? {
        try contents(name).map { String(decoding: $0, as: UTF8.self) }
    }

    /// The entry's bytes, or nil when there is no such entry.
    func contents(_ name: String) throws -> Data? {
        guard let entry = entries[name] else { return nil }
        guard entry.size <= Self.maxEntrySize else { throw ZipError.unsupported }
        guard try Self.number(data, entry.headerOffset, bytes: 4) == 0x0403_4b50 else { throw ZipError.damaged }
        let nameLength = try Self.number(data, entry.headerOffset + 26, bytes: 2)
        let extraLength = try Self.number(data, entry.headerOffset + 28, bytes: 2)
        let start = entry.headerOffset + 30 + nameLength + extraLength
        let packed = try Self.slice(data, start, entry.compressedSize)
        switch entry.method {
        case 0: return packed
        case 8: return try Self.inflate(packed, size: entry.size)
        default: throw ZipError.unsupported
        }
    }

    // MARK: - Private

    private static func directory(of data: Data) throws -> [String: Entry] {
        let endSize = 22
        guard data.count >= endSize else { throw ZipError.notAZip }
        // The end record sits last, before an optional comment of up to 64 KB.
        let earliest = max(0, data.count - endSize - 0xFFFF)
        guard let end = try stride(from: data.count - endSize, through: earliest, by: -1)
            .first(where: { try number(data, $0, bytes: 4) == 0x0605_4b50 }) else { throw ZipError.notAZip }

        var offset = try number(data, end + 16, bytes: 4)
        var entries: [String: Entry] = [:]
        for _ in 0..<(try number(data, end + 10, bytes: 2)) {
            guard try number(data, offset, bytes: 4) == 0x0201_4b50 else { throw ZipError.damaged }
            let nameLength = try number(data, offset + 28, bytes: 2)
            let name = String(decoding: try slice(data, offset + 46, nameLength), as: UTF8.self)
            entries[name] = Entry(
                method: try number(data, offset + 10, bytes: 2),
                compressedSize: try number(data, offset + 20, bytes: 4),
                size: try number(data, offset + 24, bytes: 4),
                headerOffset: try number(data, offset + 42, bytes: 4)
            )
            offset += 46 + nameLength + (try number(data, offset + 30, bytes: 2)) + (try number(data, offset + 32, bytes: 2))
        }
        return entries
    }

    private static func slice(_ data: Data, _ offset: Int, _ count: Int) throws -> Data {
        guard offset >= 0, count >= 0, offset <= data.count, count <= data.count - offset else { throw ZipError.damaged }
        let start = data.startIndex + offset
        return data.subdata(in: start..<(start + count))
    }

    /// Little-endian unsigned integer.
    private static func number(_ data: Data, _ offset: Int, bytes: Int) throws -> Int {
        guard offset >= 0, offset <= data.count - bytes else { throw ZipError.damaged }
        return (0..<bytes).reduce(0) { $0 | Int(data[data.startIndex + offset + $1]) << (8 * $1) }
    }

    private static func inflate(_ packed: Data, size: Int) throws -> Data {
        guard size > 0 else { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { target in
            packed.withUnsafeBytes { source -> Int in
                guard let to = target.bindMemory(to: UInt8.self).baseAddress,
                      let from = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(to, size, from, packed.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else { throw ZipError.damaged }
        return output
    }
}
