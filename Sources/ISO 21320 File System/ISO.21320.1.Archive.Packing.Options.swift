#if FileSystem
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Packing {

        public struct Options: Sendable {

            public var compression: ISO.`21320`.`1`.Compression.Setting

            public var replaces: Bool

            public init(compression: ISO.`21320`.`1`.Compression.Setting = .enabled, replaces: Bool = false) {
                self.compression = compression
                self.replaces = replaces
            }
        }
    }
#endif
