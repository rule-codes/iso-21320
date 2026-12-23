public import Byte
import CRC
import IETF_RFC_1951
import Time

extension ISO.`21320`.Archive {

    @frozen public struct Directory {

        public let entries: [ISO.`21320`.Archive.Directory.Entry]

        public let comment: [Byte]

        let bytes: [Byte]
    }
}

extension ISO.`21320`.Archive.Directory {

    public init(_ bytes: [Byte]) throws(ISO.`21320`.Archive.Directory.Error) {
        let end = try Self.end(in: bytes)
        let summary = try Self.summary(in: bytes, at: end)
        let commentLength: UInt16 = try Self.field(in: bytes, at: end + 20)
        let comment = try Self.slice(of: bytes, at: end + Self.length.end, count: Int(commentLength))
        var position = summary.offset
        var entries: [ISO.`21320`.Archive.Directory.Entry] = []
        for _ in 0..<summary.count {
            entries.append(try Self.entry(in: bytes, at: &position))
        }
        self.init(entries: entries, comment: comment, bytes: bytes)
    }

    public func read(
        _ entry: ISO.`21320`.Archive.Directory.Entry
    ) throws(ISO.`21320`.Archive.Directory.Error) -> [Byte] {
        guard entry.range.upperBound <= bytes.count else { throw .truncated }
        let stored = bytes[entry.range]
        let data: [Byte]
        switch entry.compression {
        case .stored:
            data = Array(stored)

        case .deflate:
            do throws(IETF.RFC.`1951`.Error) {
                data = try IETF.RFC.`1951`.decompress(stored)
            } catch {
                throw .deflate(error)
            }
        }
        guard data.count == entry.size else { throw .size(expected: entry.size, found: data.count) }
        let checksum = CRC<UInt32>.checksum(data, .v42)
        guard checksum == entry.checksum else { throw .checksum(expected: entry.checksum, found: checksum) }
        return data
    }
}

extension ISO.`21320`.Archive.Directory {

    static func entry(
        in bytes: [Byte],
        at position: inout Int
    ) throws(ISO.`21320`.Archive.Directory.Error) -> ISO.`21320`.Archive.Directory.Entry {
        let record = try Self.record(in: bytes, at: &position)
        let path = ISO.`21320`.Name(try text(record.name))
        guard record.flags & 1 == 0 else { throw .encrypted(path: path) }
        guard let compression = ISO.`21320`.Compression.Method(rawValue: record.method) else {
            throw .compression(path: path, method: record.method)
        }
        let host = record.made >> 8
        let mode = UInt16(truncatingIfNeeded: record.attributes >> 16)
        return ISO.`21320`.Archive.Directory.Entry(
            path: path,
            compression: compression,
            checksum: record.checksum,
            size: record.size,
            modified: record.modified.map { Time.Instant(secondsSinceUnixEpoch: Int64($0)) },
            mode: (host == 3 || host == 19) && mode != 0 ? ISO.`21320`.Mode(rawValue: mode) : nil,
            comment: try text(record.comment),
            fields: record.fields,
            date: record.date,
            time: record.time,
            isMarkedDirectory: record.attributes & 0x10 != 0,
            range: try data(of: record, path: path, in: bytes)
        )
    }
}

extension ISO.`21320`.Archive.Directory: Swift.Equatable {}
extension ISO.`21320`.Archive.Directory: Swift.Hashable {}
