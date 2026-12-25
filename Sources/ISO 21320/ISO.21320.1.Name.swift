extension ISO.`21320`.`1` {

    @frozen public struct Name: Hashable, RawRepresentable {

        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }

        public init(_ rawValue: String) {
            self.init(rawValue: rawValue)
        }
    }
}

extension ISO.`21320`.`1`.Name: ExpressibleByStringLiteral {

    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }
}

extension ISO.`21320`.`1`.Name: CustomStringConvertible {

    public var description: String { rawValue }
}

extension ISO.`21320`.`1`.Name {

    // SOURCE: PKWARE APPNOTE 4.4.10 and 4.4.17, the file name and its length in bytes.
    public var length: Int { rawValue.utf8.count }

    var namesDirectory: Bool { rawValue.utf8.last == UInt8(ascii: "/") }

    var isASCII: Bool { rawValue.utf8.allSatisfy { $0 < 0x80 } }
}

extension ISO.`21320`.`1`.Name {

    public var utf8: String.UTF8View { rawValue.utf8 }
}
