extension ISO.`21320`.`1` {

    @frozen public struct Mode: Hashable, RawRepresentable {

        public let rawValue: UInt16

        public init(rawValue: UInt16) {
            self.rawValue = rawValue
        }
    }
}

extension ISO.`21320`.`1`.Mode {

    public init(kind: ISO.`21320`.`1`.Mode.Kind, permissions: UInt16) {
        self.init(rawValue: kind.bits | permissions & 0o7777)
    }

    public var permissions: UInt16 { rawValue & 0o7777 }

    public var kind: ISO.`21320`.`1`.Mode.Kind? {
        switch rawValue & 0o170000 {
        case 0: nil
        case 0o100000: .file
        case 0o040000: .directory
        case 0o120000: .symbolicLink
        case let bits: .other(bits)
        }
    }
}
