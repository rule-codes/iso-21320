extension ISO.`21320`.`1`.Archive {

    @frozen public enum Error: Swift::Error, Equatable {

        case path(length: Int)

        case comment(length: Int)

        case signature

        case fields(length: Int)

        case field(identifier: UInt16)

        case modified(seconds: Int64)

        case unfinished

        case timestamp(ISO.`21320`.`1`.Timestamp.Error)
    }
}

extension ISO.`21320`.`1`.Archive.Error: Swift.Hashable {}
