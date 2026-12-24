#if FileSystem
    import File_System
    import ISO_21320

    extension ISO.`21320`.`1`.Mode {

        init(kind: ISO.`21320`.`1`.Mode.Kind, of permissions: File.System.Metadata.Permissions) {
            self.init(kind: kind, permissions: permissions.rawValue)
        }
    }
#endif
