extension ISO.`21320`.`1`.Archive {

    struct End: Equatable {
        var count: Int
        var size: Int
        var offset: Int
    }
}

extension ISO.`21320`.`1`.Archive.End {

    var isWide: Bool {
        count >= Int(UInt16.max) || [size, offset].contains(where: ISO.`21320`.`1`.Archive.Record.isWide)
    }

    func write(comment: [UInt8], to output: inout [UInt8]) {
        if isWide {
            let record = offset + size
            output.append(little: ISO.`21320`.`1`.Archive.Directory.signature.wide)
            output.append(little: UInt64(44))
            output.append(little: UInt16(0x032D))
            output.append(little: UInt16(45))
            output.append(little: UInt32(0))
            output.append(little: UInt32(0))
            output.append(little: UInt64(count))
            output.append(little: UInt64(count))
            output.append(little: UInt64(size))
            output.append(little: UInt64(offset))
            output.append(little: ISO.`21320`.`1`.Archive.Directory.signature.locator)
            output.append(little: UInt32(0))
            output.append(little: UInt64(record))
            output.append(little: UInt32(1))
        }
        output.append(little: ISO.`21320`.`1`.Archive.Directory.signature.end)
        output.append(little: UInt16(0))
        output.append(little: UInt16(0))
        output.append(little: UInt16(clamping: count))
        output.append(little: UInt16(clamping: count))
        output.append(little: UInt32(clamping: size))
        output.append(little: UInt32(clamping: offset))
        output.append(little: UInt16(comment.count))
        output.append(contentsOf: comment)
    }
}
