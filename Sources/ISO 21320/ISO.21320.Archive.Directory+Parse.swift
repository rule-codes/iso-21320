import Binary
import Byte
import Time

extension ISO.`21320`.Archive.Directory {

    static let signature = (
        central: UInt32(0x0201_4B50),
        local: UInt32(0x0403_4B50),
        end: UInt32(0x0605_4B50),
        wide: UInt32(0x0606_4B50),
        locator: UInt32(0x0706_4B50)
    )

    static let length = (end: 22, central: 46, local: 30, wide: 56, locator: 20)

    static func end(in bytes: [Byte]) throws(ISO.`21320`.Archive.Directory.Error) -> Int {
        guard bytes.count >= length.end else { throw .unterminated }
        let last = bytes.count - length.end
        let first = max(0, last - Int(UInt16.max))
        let candidates = stride(from: last, through: first, by: -1).filter { position in
            Self.integer(in: bytes, at: position) as UInt32? == Self.signature.end
        }
        let exact = candidates.first { position in
            Self.integer(in: bytes, at: position + 20) as UInt16? == UInt16(exactly: last - position)
        }
        guard let position = exact ?? candidates.first else { throw .unterminated }
        return position
    }

    static func summary(in bytes: [Byte], at end: Int) throws(ISO.`21320`.Archive.Directory.Error) -> ISO.`21320`.Archive.End {
        let disk: UInt16 = try field(in: bytes, at: end + 4)
        let count: UInt16 = try field(in: bytes, at: end + 10)
        let size: UInt32 = try field(in: bytes, at: end + 12)
        let offset: UInt32 = try field(in: bytes, at: end + 16)
        let locator = end - length.locator
        let isDeferred = disk == .max || count == .max || size == .max || offset == .max
        guard isDeferred, integer(in: bytes, at: locator) as UInt32? == signature.locator else {
            guard disk == 0 else { throw .disks }
            return ISO.`21320`.Archive.End(count: Int(count), size: try position(size), offset: try position(offset))
        }
        let disks: UInt32 = try field(in: bytes, at: locator + 16)
        guard disks <= 1 else { throw .disks }
        let record = try position(try field(in: bytes, at: locator + 8) as UInt64)
        let found: UInt32 = try field(in: bytes, at: record)
        guard found == signature.wide else { throw .signature(expected: signature.wide, found: found) }
        return ISO.`21320`.Archive.End(
            count: try position(try field(in: bytes, at: record + 32) as UInt64),
            size: try position(try field(in: bytes, at: record + 40) as UInt64),
            offset: try position(try field(in: bytes, at: record + 48) as UInt64)
        )
    }

    static func record(
        in bytes: [Byte],
        at position: inout Int
    ) throws(ISO.`21320`.Archive.Directory.Error) -> ISO.`21320`.Archive.Record {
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
        let path = ISO.`21320`.Name(try text(name))
        var fields = try Self.fields(extra, path: path)

        let compressed: UInt32 = try field(in: bytes, at: header + 20)
        let size: UInt32 = try field(in: bytes, at: header + 24)
        let offset: UInt32 = try field(in: bytes, at: header + 42)
        var wide = fields.first { $0.identifier == ISO.`21320`.Field.zip64 }?.bytes[...] ?? []
        let sizes = (
            size: try widened(size, from: &wide),
            compressed: try widened(compressed, from: &wide),
            offset: try widened(offset, from: &wide)
        )
        var modified: Int32?
        if let stamp = fields.first(where: { $0.identifier == ISO.`21320`.Field.timestamp }),
            stamp.bytes.count >= 5, stamp.bytes[0].underlying & 1 != 0
        {
            modified = integer(in: stamp.bytes, at: 1)
        }
        fields.removeAll { field in
            field.identifier == ISO.`21320`.Field.zip64 || field.identifier == ISO.`21320`.Field.timestamp
        }
        position = start + Int(nameLength) + Int(extraLength) + Int(commentLength)
        return ISO.`21320`.Archive.Record(
            made: try field(in: bytes, at: header + 4),
            flags: try field(in: bytes, at: header + 8),
            method: try field(in: bytes, at: header + 10),
            time: try field(in: bytes, at: header + 12),
            date: try field(in: bytes, at: header + 14),
            checksum: try field(in: bytes, at: header + 16),
            compressed: sizes.compressed,
            size: sizes.size,
            offset: sizes.offset,
            attributes: try field(in: bytes, at: header + 38),
            name: name,
            comment: comment,
            modified: modified,
            fields: fields
        )
    }

    static func data(
        of record: ISO.`21320`.Archive.Record,
        path: ISO.`21320`.Name,
        in bytes: [Byte]
    ) throws(ISO.`21320`.Archive.Directory.Error) -> Range<Int> {
        let local = record.offset
        let found: UInt32 = try field(in: bytes, at: local)
        guard found == signature.local else { throw .signature(expected: signature.local, found: found) }
        let flags: UInt16 = try field(in: bytes, at: local + 6)
        let nameLength: UInt16 = try field(in: bytes, at: local + 26)
        let extraLength: UInt16 = try field(in: bytes, at: local + 28)
        let name = try slice(of: bytes, at: local + length.local, count: Int(nameLength))
        let extra = try slice(of: bytes, at: local + length.local + Int(nameLength), count: Int(extraLength))
        func contradiction(_ header: ISO.`21320`.Archive.Directory.Header) -> ISO.`21320`.Archive.Directory.Error {
            .contradiction(path: path, header: header)
        }
        guard name == record.name else { throw contradiction(.name) }
        guard flags & 0x0809 == record.flags & 0x0809 else { throw contradiction(.flags) }
        guard try field(in: bytes, at: local + 8) == record.method else { throw contradiction(.method) }
        guard try field(in: bytes, at: local + 10) == record.time,
            try field(in: bytes, at: local + 12) == record.date
        else { throw contradiction(.timestamp) }

        let checksum: UInt32 = try field(in: bytes, at: local + 14)
        let compressed: UInt32 = try field(in: bytes, at: local + 18)
        let size: UInt32 = try field(in: bytes, at: local + 22)
        var sizes = (compressed: 0, size: 0)
        if compressed != .max && size != .max {
            sizes = (try position(compressed), try position(size))
        } else {
            let wide = try fields(extra, path: path).first { $0.identifier == ISO.`21320`.Field.zip64 }
            var rest = wide?.bytes[...] ?? []
            sizes.size = try widened(size, from: &rest)
            sizes.compressed = try widened(compressed, from: &rest)
        }
        let isDeferred = flags & 0x0008 != 0
        guard checksum == record.checksum || isDeferred && checksum == 0 else { throw contradiction(.checksum) }
        guard sizes.compressed == record.compressed || isDeferred && sizes.compressed == 0 else {
            throw contradiction(.compressedSize)
        }
        guard sizes.size == record.size || isDeferred && sizes.size == 0 else { throw contradiction(.size) }

        let start = local + length.local + Int(nameLength) + Int(extraLength)
        guard record.compressed <= bytes.count - start else { throw .truncated }
        return start..<start + record.compressed
    }

    static func fields(_ extra: [Byte], path: ISO.`21320`.Name) throws(ISO.`21320`.Archive.Directory.Error) -> [ISO.`21320`.Field] {
        var fields: [ISO.`21320`.Field] = []
        var position = 0
        while let identifier: UInt16 = integer(in: extra, at: position),
            let count: UInt16 = integer(in: extra, at: position + 2)
        {
            let start = position + 4
            guard Int(count) <= extra.count - start else { throw .extra(path: path) }
            fields.append(ISO.`21320`.Field(identifier: identifier, bytes: Array(extra[start..<start + Int(count)])))
            position = start + Int(count)
        }
        return fields
    }

    static func widened(_ value: UInt32, from wide: inout ArraySlice<Byte>) throws(ISO.`21320`.Archive.Directory.Error) -> Int {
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
    ) throws(ISO.`21320`.Archive.Directory.Error) -> Integer {
        guard let value: Integer = integer(in: bytes, at: offset) else { throw .truncated }
        return value
    }

    static func slice(of bytes: [Byte], at offset: Int, count: Int) throws(ISO.`21320`.Archive.Directory.Error) -> [Byte] {
        guard offset >= 0, offset <= bytes.count, count <= bytes.count - offset else { throw .truncated }
        return Array(bytes[offset..<offset + count])
    }

    static func text(_ bytes: [Byte]) throws(ISO.`21320`.Archive.Directory.Error) -> String {
        guard let text = String(validating: bytes.lazy.map(\.underlying), as: UTF8.self) else {
            throw .name(bytes)
        }
        return text
    }

    static func position(_ value: some BinaryInteger) throws(ISO.`21320`.Archive.Directory.Error) -> Int {
        guard let position = Int(exactly: value) else { throw .truncated }
        return position
    }
}
