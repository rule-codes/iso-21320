public import Time

extension ISO.`21320` {

    @frozen public struct Metadata: Hashable {

        public var timestamp: ISO.`21320`.Timestamp

        public var modified: Time.Instant?

        public var mode: ISO.`21320`.Mode?

        public var comment: String

        public var fields: [ISO.`21320`.Field]

        public init(
            timestamp: ISO.`21320`.Timestamp,
            modified: Time.Instant? = nil,
            mode: ISO.`21320`.Mode? = nil,
            comment: String = "",
            fields: [ISO.`21320`.Field] = []
        ) {
            self.timestamp = timestamp
            self.modified = modified
            self.mode = mode
            self.comment = comment
            self.fields = fields
        }
    }
}
