#if FileSystem
    public import File_System
    public import ISO_21320

    extension ISO.`21320`.`1`.Archive {

        @discardableResult
        public static func unpack(
            _ archive: File.Path,
            into folder: File.Path,
            options: Unpacking.Options = Unpacking.Options()
        ) async throws(Unpacking.Failure<Disk.Error>) -> [File.Path] {
            let source: Source<Disk.Error>
            do throws(Failure<Disk.Error, Never>) {
                source = try await Source(contentsOf: archive)
            } catch {
                throw Unpacking.Failure(written: [], reason: .archive(error))
            }
            return try await source.unpack(into: folder, options: options)
        }
    }
#endif
