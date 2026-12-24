#if FileSystem
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        public enum Names: Sendable, Hashable {

            case detected

            case exact

            case folded
        }
    }
#endif
