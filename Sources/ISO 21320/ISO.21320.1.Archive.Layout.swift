extension ISO.`21320`.`1`.Archive {

    struct Layout {
        var offset = 0
        var records: [ISO.`21320`.`1`.Archive.Record] = []
    }
}

extension ISO.`21320`.`1`.Archive.Layout {

    mutating func place(
        _ record: ISO.`21320`.`1`.Archive.Record,
        fields: [ISO.`21320`.`1`.Field],
        in output: inout [UInt8]
    ) {
        var record = record
        record.offset = offset
        let start = output.count
        record.writeLocal(fields: fields, to: &output)
        offset += output.count - start + record.compressed
        records.append(record)
    }

    mutating func complete(_ record: ISO.`21320`.`1`.Archive.Record, in output: inout [UInt8]) {
        var record = record
        record.offset = records.removeLast().offset
        let start = output.count
        record.writeDescriptor(to: &output)
        offset += record.compressed + output.count - start
        records.append(record)
    }

    func end(size: Int) -> ISO.`21320`.`1`.Archive.End {
        ISO.`21320`.`1`.Archive.End(count: records.count, size: size, offset: offset)
    }
}
