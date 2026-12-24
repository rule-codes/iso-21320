extension ISO.`21320`.`1`.Timestamp {

    @frozen public enum Error: Swift::Error, Hashable {

        case impossible(date: UInt16, time: UInt16)

        case year(Int)

        case precision
    }
}
