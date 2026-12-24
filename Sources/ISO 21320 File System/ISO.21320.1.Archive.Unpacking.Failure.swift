#if FileSystem
    public import File_System
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        public struct Failure<Fault: Swift.Error>: Swift.Error {

            public let written: [File.Path]

            public let reason: ISO.`21320`.`1`.Archive.Unpacking.Error<Fault>
        }
    }
#endif
