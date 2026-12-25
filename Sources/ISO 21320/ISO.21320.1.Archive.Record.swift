import Binary
import Byte
import Time

extension ISO.`21320`.`1`.Archive {

    @usableFromInline struct Record: Hashable, Sendable {
        var made: UInt16
        var flags: UInt16
        var method: UInt16
        var time: UInt16
        var date: UInt16
        var checksum: UInt32
        var compressed: Int
        var size: Int
        var offset: Int
        var hints: UInt16
        var attributes: UInt32
        var name: [Byte]
        var comment: [Byte]
        var modified: Int32?
        var fields: [ISO.`21320`.`1`.Field]
    }
}

extension ISO.`21320`.`1`.Archive.Record {

    static let deferred: UInt16 = 0x0008

    static func isWide(_ number: Int) -> Bool { UInt64(number) >= UInt64(UInt32.max) }

    var isWide: Bool { [size, compressed, offset].contains(where: Self.isWide) }

    private var isDeferred: Bool { flags & Self.deferred != 0 }

    // SOURCE: PKWARE APPNOTE 4.4.3, the version needed to extract: 1.0, 2.0 or 4.5.
    private var version: UInt16 {
        if isWide || isDeferred { return 45 }
        return method == 0 && name.last != Byte(bitPattern: UInt8(ascii: "/")) ? 10 : 20
    }

    // SOURCE: PKWARE APPNOTE 4.5.1 and 4.5.3, extra field framing and the ZIP64 extended information.
    func extra(wide: [Int], fields: [ISO.`21320`.`1`.Field]) -> [UInt8] {
        var extra: [UInt8] = []
        if !wide.isEmpty {
            extra.append(little: ISO.`21320`.`1`.Field.zip64)
            extra.append(little: UInt16(wide.count * 8))
            for value in wide { extra.append(little: UInt64(value)) }
        }
        for field in fields {
            extra.append(little: field.identifier)
            extra.append(little: UInt16(truncatingIfNeeded: field.bytes.count))
            extra.append(contentsOf: field.bytes.lazy.map(\.underlying))
        }
        return extra
    }

    var stated: [ISO.`21320`.`1`.Field] {
        guard let modified else { return fields }
        var bytes: [UInt8] = [1]
        bytes.append(little: modified)
        let timestamp = ISO.`21320`.`1`.Field(
            identifier: ISO.`21320`.`1`.Field.timestamp,
            bytes: bytes.map(Byte.init(bitPattern:))
        )
        return [timestamp] + fields
    }

    static func check(_ fields: [ISO.`21320`.`1`.Field]) throws(ISO.`21320`.`1`.Archive.Error) {
        let wide = 4 + 3 * 8
        let length = fields.reduce(wide) { $0 + 4 + $1.bytes.count }
        guard length <= Int(UInt16.max) else { throw .fields(length: length) }
    }

    // SOURCE: PKWARE APPNOTE 4.3.7, the local file header.
    func writeLocal(fields: [ISO.`21320`.`1`.Field], to output: inout [UInt8]) {
        let wide = isDeferred || Self.isWide(size) || Self.isWide(compressed)
        let extra = extra(wide: wide ? [size, compressed] : [], fields: fields)
        output.append(little: ISO.`21320`.`1`.Archive.Directory.signature.local)
        output.append(little: version)
        output.append(little: flags)
        output.append(little: method)
        output.append(little: time)
        output.append(little: date)
        output.append(little: checksum)
        output.append(little: wide ? .max : UInt32(compressed))
        output.append(little: wide ? .max : UInt32(size))
        output.append(little: UInt16(name.count))
        output.append(little: UInt16(extra.count))
        output.append(contentsOf: name.lazy.map(\.underlying))
        output.append(contentsOf: extra)
    }

    // SOURCE: PKWARE APPNOTE 4.3.12, the central directory file header.
    func writeCentral(to output: inout [UInt8]) {
        let extra = extra(wide: [size, compressed, offset].filter(Self.isWide), fields: stated)
        output.append(little: ISO.`21320`.`1`.Archive.Directory.signature.central)
        output.append(little: made & 0xFF00 | Swift.max(made & 0x00FF, version))
        output.append(little: version)
        output.append(little: flags)
        output.append(little: method)
        output.append(little: time)
        output.append(little: date)
        output.append(little: checksum)
        output.append(little: UInt32(clamping: compressed))
        output.append(little: UInt32(clamping: size))
        output.append(little: UInt16(name.count))
        output.append(little: UInt16(extra.count))
        output.append(little: UInt16(comment.count))
        output.append(little: UInt16(0))
        output.append(little: hints)
        output.append(little: attributes)
        output.append(little: UInt32(clamping: offset))
        output.append(contentsOf: name.lazy.map(\.underlying))
        output.append(contentsOf: extra)
        output.append(contentsOf: comment.lazy.map(\.underlying))
    }
}

extension ISO.`21320`.`1`.Archive.Record {

    init(
        path: ISO.`21320`.`1`.Name,
        metadata: ISO.`21320`.`1`.Metadata?
    ) throws(ISO.`21320`.`1`.Archive.Error) {
        let length = path.length
        guard length <= Int(UInt16.max) else { throw .path(length: length) }
        let metadata: ISO.`21320`.`1`.Metadata =
            if let metadata { metadata } else { try ISO.`21320`.`1`.Archive.metadata(for: path) }
        let remark = metadata.comment.utf8.count
        guard remark <= Int(UInt16.max) else { throw .comment(length: remark) }
        for field in metadata.fields
        where field.identifier == ISO.`21320`.`1`.Field.zip64 || field.identifier == ISO.`21320`.`1`.Field.timestamp {
            throw .field(identifier: field.identifier)
        }
        var modified: Int32?
        if let instant = metadata.modified {
            guard let seconds = Int32(exactly: instant.seconds) else { throw .modified(seconds: instant.seconds) }
            modified = seconds
        }
        let isASCII = path.isASCII && metadata.comment.utf8.allSatisfy { $0 < 0x80 }
        self.init(
            // SOURCE: PKWARE APPNOTE 4.4.2 and 4.4.4: version made by (host), and bit 11 for UTF-8.
            made: metadata.mode == nil ? 0x001E : 0x031E,
            flags: isASCII ? 0 : 0x0800,
            method: ISO.`21320`.`1`.Compression.Method.stored.rawValue,
            time: metadata.timestamp.time,
            date: metadata.timestamp.date,
            checksum: 0,
            compressed: 0,
            size: 0,
            offset: 0,
            hints: 0,
            // SOURCE: PKWARE APPNOTE 4.4.15: 0x10 is the MS-DOS directory bit, the high half is Info-ZIP's Unix mode.
            attributes: (path.namesDirectory ? 0x10 : 0) | UInt32(metadata.mode?.rawValue ?? 0) << 16,
            name: path.utf8.map(Byte.init(bitPattern:)),
            comment: metadata.comment.utf8.map(Byte.init(bitPattern:)),
            modified: modified,
            fields: metadata.fields
        )
        try Self.check(stated)
    }

    var copied: Self {
        var record = self
        record.flags &= ~Self.deferred
        return record
    }

    // SOURCE: PKWARE APPNOTE 4.3.9, the data descriptor: its signature and, in ZIP64, 8-byte sizes.
    func writeDescriptor(to output: inout [UInt8]) {
        output.append(little: ISO.`21320`.`1`.Archive.Directory.signature.descriptor)
        output.append(little: checksum)
        output.append(little: UInt64(compressed))
        output.append(little: UInt64(size))
    }
}
