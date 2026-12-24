#if FileSystem
    public import Cardinal
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        public struct Limits: Sendable, Hashable {

            public var entries: Cardinal

            public var size: Cardinal

            public var ratio: Cardinal

            public var exempt: Cardinal

            public init(
                entries: Cardinal = 100_000,
                size: Cardinal = 4_294_967_296,
                ratio: Cardinal = 200,
                exempt: Cardinal = 1_048_576
            ) {
                self.entries = entries
                self.size = size
                self.ratio = ratio
                self.exempt = exempt
            }
        }
    }
#endif
