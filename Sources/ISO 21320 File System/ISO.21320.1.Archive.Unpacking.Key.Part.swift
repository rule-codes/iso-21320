#if FileSystem
    import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking.Key {

        struct Part: Hashable {
            let text: Swift.String
            let bytes: [UInt8]
        }
    }
#endif
