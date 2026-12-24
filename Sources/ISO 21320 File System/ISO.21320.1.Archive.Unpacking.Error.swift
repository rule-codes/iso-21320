#if FileSystem
    public import Cardinal
    public import File_System
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive.Unpacking {

        public enum Error<Fault: Swift.Error>: Swift.Error {

            case archive(ISO.`21320`.`1`.Archive.Failure<Fault, Never>)

            case name(ISO.`21320`.`1`.Name)

            case throughLink(ISO.`21320`.`1`.Name)

            case link(ISO.`21320`.`1`.Name)

            case duplicate(ISO.`21320`.`1`.Name, ISO.`21320`.`1`.Name)

            case kind(ISO.`21320`.`1`.Name)

            case entries(Cardinal)

            case size(Cardinal)

            case ratio(ISO.`21320`.`1`.Name)

            case exists(File.Path)

            case stat(File.Path, Kernel.File.Stats.Error)

            case directory(File.Path, File.System.Create.Directory.Error)

            case delete(File.Path, File.System.Delete.Error)

            case symbolicLink(File.Path, File.System.Link.Symbolic.Error)

            case write(File.Path, File.System.Write.Streaming.Error)

            case permissions(File.Path)

            case times(File.Path, Kernel.File.Times.Error)

            case cancelled
        }
    }
#endif
