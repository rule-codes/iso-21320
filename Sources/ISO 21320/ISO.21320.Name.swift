extension ISO.`21320` {

    @frozen public struct Name: Sendable, Hashable, RawRepresentable {

        public let rawValue: String

        public init(rawValue: String) {
            self.rawValue = rawValue
        }

        public init(_ rawValue: String) {
            self.init(rawValue: rawValue)
        }
    }
}

extension ISO.`21320`.Name: ExpressibleByStringLiteral {

    public init(stringLiteral value: String) {
        self.init(rawValue: value)
    }
}

extension ISO.`21320`.Name: CustomStringConvertible {

    public var description: String { rawValue }
}

extension ISO.`21320`.Name {

    public var length: Int { rawValue.utf8.count }

    var isASCII: Bool { rawValue.utf8.allSatisfy { $0 < 0x80 } }
}

extension ISO.`21320`.Name {

    public var utf8: String.UTF8View { rawValue.utf8 }
}
