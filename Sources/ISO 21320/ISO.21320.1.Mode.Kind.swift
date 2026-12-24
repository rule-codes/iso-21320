extension ISO.`21320`.`1`.Mode {

    @frozen public enum Kind: Hashable {

        case file

        case directory

        case symbolicLink

        case other(UInt16)
    }
}

extension ISO.`21320`.`1`.Mode.Kind {

    var bits: UInt16 {
        switch self {
        case .file: 0o100000
        case .directory: 0o040000
        case .symbolicLink: 0o120000
        case .other(let bits): bits & 0o170000
        }
    }
}
