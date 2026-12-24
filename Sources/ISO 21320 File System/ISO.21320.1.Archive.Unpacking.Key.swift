#if FileSystem
    import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        struct Key: Hashable {
            let parts: [Part]
        }
    }

    extension ISO.`21320`.`1`.Archive.Unpacking.Key {

        init(_ components: some Swift.Sequence<Swift.String>, folded: Bool) {
            self.parts = components.map {
                folded ? Part(text: $0.lowercased(), bytes: []) : Part(text: "", bytes: Array($0.utf8))
            }
        }
    }
#endif
