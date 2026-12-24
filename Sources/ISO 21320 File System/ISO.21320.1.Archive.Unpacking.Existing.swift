#if FileSystem
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        public enum Existing: Sendable, Hashable {

            case refused

            case kept

            case replaced
        }
    }
#endif
