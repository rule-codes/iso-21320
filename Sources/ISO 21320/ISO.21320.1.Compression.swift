extension ISO.`21320`.`1`.Compression {

    @frozen public enum Method: UInt16, Hashable {

        case stored = 0

        case deflate = 8
    }
}
