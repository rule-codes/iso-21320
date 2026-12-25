public import Byte
public import Cardinal

extension ISO.`21320`.`1`.Archive {

    @frozen public struct Directory {

        public let entries: [ISO.`21320`.`1`.Archive.Directory.Entry]

        public let comment: [Byte]

        let bytes: [Byte]
    }
}

extension ISO.`21320`.`1`.Archive.Directory {

    public init(_ bytes: [Byte]) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        var listing = Listing(count: bytes.count)
        while let range = listing.wanted { try listing.take(Array(bytes[range])) }
        self.init(entries: listing.entries, comment: listing.comment, bytes: bytes)
        for entry in entries { _ = try local(entry) }
    }

    public func read(
        _ entry: ISO.`21320`.`1`.Archive.Directory.Entry,
        limit: Cardinal = .max
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> [Byte] {
        guard Cardinal(UInt(entry.size)) <= limit else { throw .limit(path: entry.path, size: entry.size) }
        var contents = Contents(entry, in: try local(entry).data)
        var data: [Byte] = []
        while let range = contents.wanted { try contents.take(Array(bytes[range]), into: &data) }
        try contents.finish()
        return data
    }
}

extension ISO.`21320`.`1`.Archive.Directory {

    func local(
        _ entry: ISO.`21320`.`1`.Archive.Directory.Entry
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> (fields: [ISO.`21320`.`1`.Field], data: Range<Int>) {
        let fixed = try Self.slice(of: bytes, at: entry.record.offset, count: Self.length.local)
        let length = try Self.headerLength(in: fixed)
        let header = try Self.slice(of: bytes, at: entry.record.offset, count: length)
        return (try entry.check(header), try entry.data(after: length, in: bytes.count))
    }

    // SOURCE: PKWARE APPNOTE 4.4.4 and 4.4.5: bit 0 marks encryption; the numbers of the methods.
    static func entry(
        in bytes: [Byte],
        at position: inout Int
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> ISO.`21320`.`1`.Archive.Directory.Entry {
        let record = try Self.record(in: bytes, at: &position)
        let path = ISO.`21320`.`1`.Name(try text(record.name))
        guard record.flags & 1 == 0 else { throw .encrypted(path: path) }
        guard let compression = ISO.`21320`.`1`.Compression.Method(rawValue: record.method) else {
            throw .compression(path: path, method: record.method)
        }
        return ISO.`21320`.`1`.Archive.Directory.Entry(
            path: path,
            compression: compression,
            comment: try text(record.comment),
            record: record
        )
    }
}

extension ISO.`21320`.`1`.Archive.Directory: Swift.Equatable {}
extension ISO.`21320`.`1`.Archive.Directory: Swift.Hashable {}
