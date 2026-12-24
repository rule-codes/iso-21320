public import Time

extension ISO.`21320`.`1` {

    @frozen public struct Metadata: Hashable {

        public var timestamp: ISO.`21320`.`1`.Timestamp

        public var modified: Time.Instant?

        public var mode: ISO.`21320`.`1`.Mode?

        public var comment: String

        public var fields: [ISO.`21320`.`1`.Field]

        public init(
            timestamp: ISO.`21320`.`1`.Timestamp,
            modified: Time.Instant? = nil,
            mode: ISO.`21320`.`1`.Mode? = nil,
            comment: String = "",
            fields: [ISO.`21320`.`1`.Field] = []
        ) {
            self.timestamp = timestamp
            self.modified = modified
            self.mode = mode
            self.comment = comment
            self.fields = fields
        }
    }
}
