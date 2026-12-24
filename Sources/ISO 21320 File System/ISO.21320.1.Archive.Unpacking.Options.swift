#if FileSystem
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        public struct Options: Sendable {

            public var limits: Limits

            public var existing: Existing

            public var links: Links

            public var names: Names

            public init(
                limits: Limits = Limits(),
                existing: Existing = .refused,
                links: Links = .inside,
                names: Names = .detected
            ) {
                self.limits = limits
                self.existing = existing
                self.links = links
                self.names = names
            }
        }
    }
#endif
