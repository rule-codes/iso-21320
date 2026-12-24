import Product_Macro
public import Time

extension ISO.`21320`.`1` {

    @Memberwise
    @frozen public struct Metadata: Hashable {

        public var timestamp: ISO.`21320`.`1`.Timestamp

        public var modified: Time.Instant?

        public var mode: ISO.`21320`.`1`.Mode?

        public var comment: String = ""

        public var fields: [ISO.`21320`.`1`.Field] = []
    }
}
