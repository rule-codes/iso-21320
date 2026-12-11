extension ISO.`21320`.Archive.Directory {

    @frozen public struct Entry: Sendable, Hashable {

        // swift-linter:disable:next raw concept
        // REASON: An archive entry's name inside a ZIP, forward-slash text the format defines, not a path on this file system; looked at Path (File.Path), whose platform code units and refusals don't describe it.
        public let path: String

        public let compression: ISO.`21320`.Compression.Method

        public let checksum: UInt32

        public let size: Int

        let range: Range<Int>
    }
}
