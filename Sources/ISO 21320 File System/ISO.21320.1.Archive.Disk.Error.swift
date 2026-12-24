#if FileSystem
    public import File_System
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Disk {

        public enum Error: Swift.Error, Sendable {

            case open(Kernel.File.Open.Error)

            case stat(Kernel.File.Stats.Error)

            case seek(Kernel.File.Seek.Error)

            case read(Kernel.IO.Read.Error)
        }
    }
#endif
