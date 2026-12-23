public import Time

extension ISO.`21320`.Archive.Directory {

    @frozen public struct Entry: Hashable {

        public let path: ISO.`21320`.Name

        public let compression: ISO.`21320`.Compression.Method

        public let checksum: UInt32

        public let size: Int

        public let modified: Time.Instant?

        public let mode: ISO.`21320`.Mode?

        public let comment: String

        public let fields: [ISO.`21320`.Field]

        let date: UInt16

        let time: UInt16

        let isMarkedDirectory: Bool

        let range: Range<Int>
    }
}

extension ISO.`21320`.Archive.Directory.Entry {

    public var kind: ISO.`21320`.Mode.Kind {
        if let kind = mode?.kind { return kind }
        return isMarkedDirectory || path.namesDirectory ? .directory : .file
    }

    public var timestamp: ISO.`21320`.Timestamp {
        get throws(ISO.`21320`.Timestamp.Error) {
            try ISO.`21320`.Timestamp(date: date, time: time)
        }
    }

    public var metadata: ISO.`21320`.Metadata {
        get throws(ISO.`21320`.Timestamp.Error) {
            ISO.`21320`.Metadata(
                timestamp: try timestamp,
                modified: modified,
                mode: mode,
                comment: comment,
                fields: fields
            )
        }
    }
}
