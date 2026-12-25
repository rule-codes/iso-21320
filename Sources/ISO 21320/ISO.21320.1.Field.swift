public import Byte

extension ISO.`21320`.`1` {

    @frozen public struct Field: Hashable {

        public let identifier: UInt16

        public let bytes: [Byte]

        public init(identifier: UInt16, bytes: [Byte]) {
            self.identifier = identifier
            self.bytes = bytes
        }
    }
}

extension ISO.`21320`.`1`.Field {

    // SOURCE: PKWARE APPNOTE 4.5.2, the identifiers of extra fields; 0x5455 is a third party's (4.6.1).
    static let zip64: UInt16 = 0x0001

    static let timestamp: UInt16 = 0x5455
}
