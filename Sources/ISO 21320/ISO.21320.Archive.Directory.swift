internal import Binary
public import Byte
import CRC
import IETF_RFC_1951

extension ISO.`21320`.Archive {

    @frozen public struct Directory {

        public let entries: [ISO.`21320`.Archive.Directory.Entry]

        let bytes: [Byte]
    }
}

extension ISO.`21320`.Archive.Directory {

    public init(_ bytes: [Byte]) throws(ISO.`21320`.Archive.Directory.Error) {
        let end = try Self.end(in: bytes)
        let count: UInt16 = try Self.field(in: bytes, at: end + 10)
        let size: UInt32 = try Self.field(in: bytes, at: end + 12)
        let offset: UInt32 = try Self.field(in: bytes, at: end + 16)
        guard count != .max, size != .max, offset != .max else { throw .zip64 }
        var position = try Self.position(offset)
        let entries = try (0..<Int(count)).map { _ throws(ISO.`21320`.Archive.Directory.Error) in
            try Self.entry(in: bytes, at: &position)
        }
        self.init(entries: entries, bytes: bytes)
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

    static let signature = (
        central: UInt32(0x0201_4B50),
        local: UInt32(0x0403_4B50),
        end: UInt32(0x0605_4B50)
    )

    static let length = (end: 22, central: 46, local: 30)

    static func end(in bytes: [Byte]) throws(ISO.`21320`.Archive.Directory.Error) -> Int {
        guard bytes.count >= length.end else { throw .unterminated }
        let last = bytes.count - length.end
        let first = max(0, last - Int(UInt16.max))
        guard
            let position = stride(from: last, through: first, by: -1).first(where: { position in
                Self.integer(in: bytes, at: position) as UInt32? == Self.signature.end
            })
        else { throw .unterminated }
        return position
    }

    static func entry(
        in bytes: [Byte],
        at position: inout Int
    ) throws(ISO.`21320`.Archive.Directory.Error) -> ISO.`21320`.Archive.Directory.Entry {
        let header = position
        let signature: UInt32 = try field(in: bytes, at: header)
        guard signature == Self.signature.central else {
            throw .signature(expected: Self.signature.central, found: signature)
        }
        let flags: UInt16 = try field(in: bytes, at: header + 8)
        let method: UInt16 = try field(in: bytes, at: header + 10)
        let checksum: UInt32 = try field(in: bytes, at: header + 16)
        let compressed: UInt32 = try field(in: bytes, at: header + 20)
        let size: UInt32 = try field(in: bytes, at: header + 24)
        let name: UInt16 = try field(in: bytes, at: header + 28)
        let extra: UInt16 = try field(in: bytes, at: header + 30)
        let comment: UInt16 = try field(in: bytes, at: header + 32)
        let offset: UInt32 = try field(in: bytes, at: header + 42)
        let path = try ISO.`21320`.Name(text(in: bytes, at: header + length.central, count: Int(name)))
        guard compressed != .max, size != .max, offset != .max else { throw .zip64 }
        guard flags & 1 == 0 else { throw .encrypted(path: path) }
        guard let compression = ISO.`21320`.Compression.Method(rawValue: method) else {
            throw .compression(path: path, method: method)
        }
        let local = try Self.position(offset)
        let found: UInt32 = try field(in: bytes, at: local)
        guard found == Self.signature.local else { throw .signature(expected: Self.signature.local, found: found) }
        let prefix: (name: UInt16, extra: UInt16) = (
            try field(in: bytes, at: local + 26),
            try field(in: bytes, at: local + 28)
        )
        let start = local + length.local + Int(prefix.name) + Int(prefix.extra)
        let stored = try Self.position(compressed)
        let uncompressed = try Self.position(size)
        guard start <= bytes.count, stored <= bytes.count - start else { throw .truncated }
        position = header + length.central + Int(name) + Int(extra) + Int(comment)
        return ISO.`21320`.Archive.Directory.Entry(
            path: path,
            compression: compression,
            checksum: checksum,
            size: uncompressed,
            range: start..<start + stored
        )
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

    static func text(
        in bytes: [Byte],
        at offset: Int,
        count: Int
    ) throws(ISO.`21320`.Archive.Directory.Error) -> String {
        guard offset <= bytes.count, count <= bytes.count - offset else { throw .truncated }
        let name = bytes[offset..<offset + count]
        guard let text = String(validating: name.lazy.map(\.underlying), as: UTF8.self) else {
            throw .name(Array(name))
        }
        return text
    }

    static func position(_ value: UInt32) throws(ISO.`21320`.Archive.Directory.Error) -> Int {
        guard let position = Int(exactly: value) else { throw .truncated }
        return position
    }
}

extension ISO.`21320`.Archive.Directory: Swift.Equatable {}
extension ISO.`21320`.Archive.Directory: Swift.Hashable {}
