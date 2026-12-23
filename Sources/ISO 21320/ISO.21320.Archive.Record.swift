import Binary
import Byte

extension ISO.`21320`.Archive {

    struct Record: Equatable {
        var made: UInt16
        var flags: UInt16
        var method: UInt16
        var time: UInt16
        var date: UInt16
        var checksum: UInt32
        var compressed: Int
        var size: Int
        var offset: Int
        var attributes: UInt32
        var name: [Byte]
        var comment: [Byte]
        var modified: Int32?
        var fields: [ISO.`21320`.Field]
    }
}

extension ISO.`21320`.Archive.Record {

    static func isWide(_ number: Int) -> Bool { UInt64(number) >= UInt64(UInt32.max) }

    var isWide: Bool { [size, compressed, offset].contains(where: Self.isWide) }

    private var version: UInt16 {
        if isWide { return 45 }
        return method == 0 && name.last != Byte(bitPattern: UInt8(ascii: "/")) ? 10 : 20
    }

    func extra(wide: [Int]) -> [UInt8] {
        var extra: [UInt8] = []
        if !wide.isEmpty {
            extra.append(little: ISO.`21320`.Field.zip64)
            extra.append(little: UInt16(wide.count * 8))
            for value in wide { extra.append(little: UInt64(value)) }
        }
        if let modified {
            extra.append(little: ISO.`21320`.Field.timestamp)
            extra.append(little: UInt16(5))
            extra.append(1)
            extra.append(little: modified)
        }
        for field in fields {
            extra.append(little: field.identifier)
            extra.append(little: UInt16(truncatingIfNeeded: field.bytes.count))
            extra.append(contentsOf: field.bytes.lazy.map(\.underlying))
        }
        return extra
    }

    var extraLength: Int {
        let wide = 4 + 3 * 8
        let timestamp = modified == nil ? 0 : 9
        return fields.reduce((isWide ? wide : 0) + timestamp) { $0 + 4 + $1.bytes.count }
    }

    func writeLocal(to output: inout [UInt8]) {
        let wide = Self.isWide(size) || Self.isWide(compressed)
        let extra = extra(wide: wide ? [size, compressed] : [])
        output.append(little: ISO.`21320`.Archive.Directory.signature.local)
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

    func writeCentral(to output: inout [UInt8]) {
        let extra = extra(wide: [size, compressed, offset].filter(Self.isWide))
        output.append(little: ISO.`21320`.Archive.Directory.signature.central)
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
        output.append(little: UInt16(0))
        output.append(little: attributes)
        output.append(little: UInt32(clamping: offset))
        output.append(contentsOf: name.lazy.map(\.underlying))
        output.append(contentsOf: extra)
        output.append(contentsOf: comment.lazy.map(\.underlying))
    }
}
