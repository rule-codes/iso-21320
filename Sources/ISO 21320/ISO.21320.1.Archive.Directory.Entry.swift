public import Time

extension ISO.`21320`.`1`.Archive.Directory {

    @frozen public struct Entry: Hashable {

        public let path: ISO.`21320`.`1`.Name

        public let compression: ISO.`21320`.`1`.Compression.Method

        public let comment: String

        let record: ISO.`21320`.`1`.Archive.Record
    }
}

extension ISO.`21320`.`1`.Archive.Directory.Entry {

    public var checksum: UInt32 { record.checksum }

    public var size: Int { record.size }

    public var compressedSize: Int { record.compressed }

    // SOURCE: PKWARE APPNOTE 4.6.1 lists 0x5455; the layout of the Unix time is Info-ZIP's.
    public var modified: Time.Instant? {
        record.modified.map { Time.Instant(secondsSinceUnixEpoch: Int64($0)) }
    }

    // SOURCE: PKWARE APPNOTE 4.4.15 leaves attributes to the host; the Unix mode is Info-ZIP's use.
    public var mode: ISO.`21320`.`1`.Mode? {
        let host = record.made >> 8
        let mode = UInt16(truncatingIfNeeded: record.attributes >> 16)
        return (host == 3 || host == 19) && mode != 0 ? ISO.`21320`.`1`.Mode(rawValue: mode) : nil
    }

    public var fields: [ISO.`21320`.`1`.Field] { record.fields }

    public var kind: ISO.`21320`.`1`.Mode.Kind {
        if let kind = mode?.kind { return kind }
        return record.attributes & 0x10 != 0 || path.namesDirectory ? .directory : .file
    }

    public var timestamp: ISO.`21320`.`1`.Timestamp {
        get throws(ISO.`21320`.`1`.Timestamp.Error) {
            try ISO.`21320`.`1`.Timestamp(date: record.date, time: record.time)
        }
    }

    public var metadata: ISO.`21320`.`1`.Metadata {
        get throws(ISO.`21320`.`1`.Timestamp.Error) {
            ISO.`21320`.`1`.Metadata(
                timestamp: try timestamp,
                modified: modified,
                mode: mode,
                comment: comment,
                fields: fields
            )
        }
    }
}
