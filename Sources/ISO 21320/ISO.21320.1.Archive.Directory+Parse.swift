import Binary
import Byte
import Time

extension ISO.`21320`.`1`.Archive.Directory {

    // SOURCE: PKWARE APPNOTE 4.3, the signature of each record.
    static let signature = (
        central: UInt32(0x0201_4B50),
        local: UInt32(0x0403_4B50),
        end: UInt32(0x0605_4B50),
        wide: UInt32(0x0606_4B50),
        locator: UInt32(0x0706_4B50),
        descriptor: UInt32(0x0807_4B50)
    )

    static let length = (end: 22, central: 46, local: 30, wide: 56, locator: 20)

    // SOURCE: PKWARE APPNOTE 4.3.16, the end record is found before a comment of at most 65,535 bytes.
    static func ends(in tail: [Byte]) -> (exact: Int?, last: Int?) {
        guard tail.count >= length.end else { return (nil, nil) }
        let last = tail.count - length.end
        let first = max(0, last - Int(UInt16.max))
        let candidates = stride(from: last, through: first, by: -1).lazy.filter { position in
            Self.integer(in: tail, at: position) as UInt32? == Self.signature.end
        }
        let exact = candidates.first { position in
            Self.integer(in: tail, at: position + 20) as UInt16? == UInt16(exactly: last - position)
        }
        return (exact, exact ?? candidates.first { _ in true })
    }

    static func recordLength(in bytes: [Byte], at header: Int) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> Int? {
        guard let found: UInt32 = integer(in: bytes, at: header) else { return nil }
        guard found == signature.central else {
            throw .signature(expected: signature.central, found: found)
        }
        guard let name: UInt16 = integer(in: bytes, at: header + 28),
            let extra: UInt16 = integer(in: bytes, at: header + 30),
            let comment: UInt16 = integer(in: bytes, at: header + 32)
        else { return nil }
        let whole = length.central + Int(name) + Int(extra) + Int(comment)
        return whole <= bytes.count - header ? whole : nil
    }

    // SOURCE: PKWARE APPNOTE 4.3.12, the central directory file header, read.
    static func record(
        in bytes: [Byte],
        at position: inout Int
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> ISO.`21320`.`1`.Archive.Record {
        let header = position
        let found: UInt32 = try field(in: bytes, at: header)
        guard found == signature.central else {
            throw .signature(expected: signature.central, found: found)
        }
        let nameLength: UInt16 = try field(in: bytes, at: header + 28)
        let extraLength: UInt16 = try field(in: bytes, at: header + 30)
        let commentLength: UInt16 = try field(in: bytes, at: header + 32)
        let start = header + length.central
        let name = try slice(of: bytes, at: start, count: Int(nameLength))
        let extra = try slice(of: bytes, at: start + Int(nameLength), count: Int(extraLength))
        let comment = try slice(of: bytes, at: start + Int(nameLength) + Int(extraLength), count: Int(commentLength))
        let path = ISO.`21320`.`1`.Name(try text(name))
        var fields = try Self.fields(extra, path: path)

        let compressed: UInt32 = try field(in: bytes, at: header + 20)
        let size: UInt32 = try field(in: bytes, at: header + 24)
        let offset: UInt32 = try field(in: bytes, at: header + 42)
        var wide = ArraySlice(fields.first { $0.identifier == ISO.`21320`.`1`.Field.zip64 }?.bytes ?? [])
        let sizes = (
            size: try widened(size, from: &wide),
            compressed: try widened(compressed, from: &wide),
            offset: try widened(offset, from: &wide)
        )
        var modified: Int32?
        if let stamp = fields.first(where: { $0.identifier == ISO.`21320`.`1`.Field.timestamp }),
            stamp.bytes.count >= 5, stamp.bytes[0].underlying & 1 != 0
        {
            modified = integer(in: stamp.bytes, at: 1)
        }
        fields.removeAll { field in
            field.identifier == ISO.`21320`.`1`.Field.zip64 || field.identifier == ISO.`21320`.`1`.Field.timestamp
        }
        position = start + Int(nameLength) + Int(extraLength) + Int(commentLength)
        return ISO.`21320`.`1`.Archive.Record(
            made: try field(in: bytes, at: header + 4),
            flags: try field(in: bytes, at: header + 8),
            method: try field(in: bytes, at: header + 10),
            time: try field(in: bytes, at: header + 12),
            date: try field(in: bytes, at: header + 14),
            checksum: try field(in: bytes, at: header + 16),
            compressed: sizes.compressed,
            size: sizes.size,
            offset: sizes.offset,
            hints: try field(in: bytes, at: header + 36),
            attributes: try field(in: bytes, at: header + 38),
            name: name,
            comment: comment,
            modified: modified,
            fields: fields
        )
    }

    // SOURCE: PKWARE APPNOTE 4.3.7, the length of a local file header.
    static func headerLength(in fixed: [Byte]) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> Int {
        let found: UInt32 = try field(in: fixed, at: 0)
        guard found == signature.local else { throw .signature(expected: signature.local, found: found) }
        let name: UInt16 = try field(in: fixed, at: 26)
        let extra: UInt16 = try field(in: fixed, at: 28)
        return length.local + Int(name) + Int(extra)
    }

    // SOURCE: PKWARE APPNOTE 4.5.1, each extra field is an identifier, a size and that many bytes.
    static func fields(_ extra: [Byte], path: ISO.`21320`.`1`.Name) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> [ISO.`21320`.`1`.Field] {
        var fields: [ISO.`21320`.`1`.Field] = []
        var position = 0
        while let identifier: UInt16 = integer(in: extra, at: position),
            let count: UInt16 = integer(in: extra, at: position + 2)
        {
            let start = position + 4
            guard Int(count) <= extra.count - start else { throw .extra(path: path) }
            fields.append(ISO.`21320`.`1`.Field(identifier: identifier, bytes: Array(extra[start..<start + Int(count)])))
            position = start + Int(count)
        }
        return fields
    }

    // SOURCE: PKWARE APPNOTE 4.5.3, the ZIP64 values stand in order, only for fields that defer.
    static func widened(_ value: UInt32, from wide: inout ArraySlice<Byte>) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> Int {
        guard value == .max else { return try position(value) }
        guard wide.count >= 8, let number = UInt64(bytes: wide.prefix(8)) else { throw .zip64 }
        wide = wide.dropFirst(8)
        return try position(number)
    }

    static func integer<Integer: FixedWidthInteger>(in bytes: [Byte], at offset: Int) -> Integer? {
        let width = MemoryLayout<Integer>.size
        guard offset >= 0, offset <= bytes.count - width else { return nil }
        return Integer(bytes: bytes[offset..<offset + width])
    }

    static func field<Integer: FixedWidthInteger>(
        in bytes: [Byte],
        at offset: Int
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> Integer {
        guard let value: Integer = integer(in: bytes, at: offset) else { throw .truncated }
        return value
    }

    static func slice(of bytes: [Byte], at offset: Int, count: Int) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> [Byte] {
        guard offset >= 0, offset <= bytes.count, count <= bytes.count - offset else { throw .truncated }
        return Array(bytes[offset..<offset + count])
    }

    // SOURCE: PKWARE APPNOTE appendix D departed from: unflagged names are read as UTF-8, not code page 437.
    static func text(_ bytes: [Byte]) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> String {
        guard let text = String(validating: bytes.lazy.map(\.underlying), as: UTF8.self) else {
            throw .name(bytes)
        }
        return text
    }

    static func position(_ value: some BinaryInteger) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> Int {
        guard let position = Int(exactly: value) else { throw .truncated }
        return position
    }
}
