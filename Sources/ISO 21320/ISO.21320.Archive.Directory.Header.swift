extension ISO.`21320`.Archive.Directory {

    @frozen public enum Header: Hashable {

        case name

        case flags

        case method

        case timestamp

        case checksum

        case compressedSize

        case size
    }
}
