extension ISO.`21320`.`1`.Archive {

    @frozen public enum Failure<Source: Swift::Error, Destination: Swift::Error>: Swift::Error {

        case source(Source)

        case destination(Destination)

        case directory(ISO.`21320`.`1`.Archive.Directory.Error)

        case archive(ISO.`21320`.`1`.Archive.Error)
    }
}

extension ISO.`21320`.`1`.Archive.Failure where Destination == Never {

    func widened<Other>() -> ISO.`21320`.`1`.Archive.Failure<Source, Other> {
        switch self {
        case .source(let error): .source(error)
        case .directory(let error): .directory(error)
        case .archive(let error): .archive(error)
        }
    }
}

extension ISO.`21320`.`1`.Archive.Failure: Swift.Equatable where Source: Swift.Equatable, Destination: Swift.Equatable {}
extension ISO.`21320`.`1`.Archive.Failure: Swift.Hashable where Source: Swift.Hashable, Destination: Swift.Hashable {}
