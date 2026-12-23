extension Array where Element == UInt8 {

    mutating func append<Integer: FixedWidthInteger>(little value: Integer) {
        var remaining = value.littleEndian
        Swift.withUnsafeBytes(of: &remaining) { unsafe append(contentsOf: $0) }
    }
}
