extension ISO.`21320`.Compression {

    @frozen public enum Method: UInt16, Sendable, Hashable {

        case stored = 0

        case deflate = 8
    }
}
