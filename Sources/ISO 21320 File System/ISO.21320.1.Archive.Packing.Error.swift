#if FileSystem
    public import File_System
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Packing {

        public enum Error<Destination: Swift.Error>: Swift.Error {

            case destination(Destination)

            case archive(ISO.`21320`.`1`.Archive.Error)

            case stat(File.Path, Kernel.File.Stats.Error)

            case listing(File.Directory.Walk.Error)

            case open(File.Path, Kernel.File.Open.Error)

            case read(File.Path, Kernel.IO.Read.Error)

            case link(File.Path, File.System.Link.Read.Target.Error)

            case unsupported(File.Path)

            case cancelled
        }
    }
#endif
