extension ISO.`21320`.Archive.Directory {

    @frozen public struct Entry: Sendable, Hashable {

        public let path: ISO.`21320`.Name

        public let compression: ISO.`21320`.Compression.Method

        public let checksum: UInt32

        public let size: Int

        let range: Range<Int>
    }
}
