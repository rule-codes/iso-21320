extension ISO.`21320`.`1`.Compression {

    @frozen public enum Method: UInt16, Hashable {

        // SOURCE: PKWARE APPNOTE 4.4.5, compression method 0 is stored and 8 is deflate.
        case stored = 0

        case deflate = 8
    }
}
