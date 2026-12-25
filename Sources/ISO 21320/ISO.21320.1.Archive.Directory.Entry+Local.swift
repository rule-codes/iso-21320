import Byte

extension ISO.`21320`.`1`.Archive.Directory.Entry {

    // SOURCE: PKWARE APPNOTE 4.4.4, bit 3: a local header may state zero checksum and sizes.
    func check(
        _ header: [Byte]
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> [ISO.`21320`.`1`.Field] {
        typealias Directory = ISO.`21320`.`1`.Archive.Directory
        func contradiction(_ header: Directory.Header) -> Directory.Error { .contradiction(path: path, header: header) }
        let flags: UInt16 = try Directory.field(in: header, at: 6)
        let nameLength: UInt16 = try Directory.field(in: header, at: 26)
        let extra = Directory.length.local + Int(nameLength)
        let name = try Directory.slice(of: header, at: Directory.length.local, count: Int(nameLength))
        guard name == record.name else { throw contradiction(.name) }
        guard flags & 0x0809 == record.flags & 0x0809 else { throw contradiction(.flags) }
        guard try Directory.field(in: header, at: 8) == record.method else { throw contradiction(.method) }
        guard try Directory.field(in: header, at: 10) == record.time,
            try Directory.field(in: header, at: 12) == record.date
        else { throw contradiction(.timestamp) }

        let fields = try Directory.fields(
            try Directory.slice(of: header, at: extra, count: header.count - extra),
            path: path
        )
        let checksum: UInt32 = try Directory.field(in: header, at: 14)
        let narrow: (compressed: UInt32, size: UInt32) = (
            try Directory.field(in: header, at: 18), try Directory.field(in: header, at: 22)
        )
        var wide = ArraySlice(fields.first { $0.identifier == ISO.`21320`.`1`.Field.zip64 }?.bytes ?? [])
        let size = try Directory.widened(narrow.size, from: &wide)
        let compressed = try Directory.widened(narrow.compressed, from: &wide)
        let isDeferred = flags & ISO.`21320`.`1`.Archive.Record.deferred != 0
        guard checksum == record.checksum || isDeferred && checksum == 0 else { throw contradiction(.checksum) }
        guard compressed == record.compressed || isDeferred && compressed == 0 else {
            throw contradiction(.compressedSize)
        }
        guard size == record.size || isDeferred && size == 0 else { throw contradiction(.size) }
        return fields.filter { $0.identifier != ISO.`21320`.`1`.Field.zip64 }
    }

    func data(after header: Int, in count: Int) throws(ISO.`21320`.`1`.Archive.Directory.Error) -> Range<Int> {
        let start = record.offset + header
        guard record.compressed <= count - start else { throw .truncated }
        return start..<start + record.compressed
    }
}
