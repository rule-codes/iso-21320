extension ISO.`21320`.Archive {

    @frozen public enum Error: Swift::Error, Equatable {

        case path(length: Int)

        case entry(size: Int)

        case entries(count: Int)

        case archive(size: Int)
    }
}

extension ISO.`21320`.Archive.Error: Swift.Hashable {}
