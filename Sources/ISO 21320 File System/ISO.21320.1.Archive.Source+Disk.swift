#if FileSystem
    public import File_System
    public import ISO_21320
    internal import Cardinal
    internal import _Concurrency

    extension ISO.`21320`.`1`.Archive.Source where Fault == ISO.`21320`.`1`.Archive.Disk.Error {

        public init(
            contentsOf path: File.Path
        ) async throws(ISO.`21320`.`1`.Archive.Failure<Fault, Never>) {
            let size: Cardinal
            let handle: File.Handle
            do throws(Kernel.File.Stats.Error) {
                size = Cardinal(UInt(clamping: try File.System.Stat.info(at: path).size.underlying))
            } catch {
                throw .source(.stat(error))
            }
            do throws(Kernel.File.Open.Error) {
                handle = try File.Handle.open(path, mode: .read)
            } catch {
                throw .source(.open(error))
            }
            let shared = ISO.`21320`.`1`.Archive.Disk.Handle(handle)
            try await self.init(count: size) { position, output throws(Fault) in
                try shared.read(at: position, into: &output)
            }
        }
    }
#endif
