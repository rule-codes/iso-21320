#if FileSystem
    public import File_System
    public import ISO_21320
    public import Stream
    internal import _Concurrency

    extension ISO.`21320`.`1`.Archive.Writer where Destination: ~Copyable {

        @discardableResult
        public mutating func add(
            contentsOf root: File.Path,
            compression: ISO.`21320`.`1`.Compression.Setting = .enabled
        ) async throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination.Failure>) -> [ISO.`21320`.`1`.Name] {
            let items: [ISO.`21320`.`1`.Archive.Packing.Item] = try ISO.`21320`.`1`.Archive.Packing.Item.all(
                of: root,
                except: nil,
                failing: Destination.Failure.self
            )
            return try await add(items, compression: compression)
        }

        mutating func add(
            _ items: [ISO.`21320`.`1`.Archive.Packing.Item],
            compression: ISO.`21320`.`1`.Compression.Setting
        ) async throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination.Failure>) -> [ISO.`21320`.`1`.Name] {
            var names: [ISO.`21320`.`1`.Name] = []
            for item in items {
                guard !Task.isCancelled else { throw .cancelled }
                let name = ISO.`21320`.`1`.Name(item.name)
                let metadata: ISO.`21320`.`1`.Metadata
                do throws(ISO.`21320`.`1`.Archive.Error) { metadata = try item.metadata } catch { throw .archive(error) }
                switch item.kind {
                case .file:
                    try await add(file: item.path, as: name, compression: compression, metadata: metadata)

                case .symbolicLink:
                    let target: File.Path
                    do throws(File.System.Link.Read.Target.Error) {
                        target = try File.System.Link.Read.Target.target(of: item.path)
                    } catch {
                        throw .link(item.path, error)
                    }
                    try await add(data: Array(Swift.String(target).utf8), as: name, metadata: metadata)

                default:
                    try await add(data: [], as: name, metadata: metadata)
                }
                names.append(name)
            }
            return names
        }

        private mutating func add(
            data: [UInt8],
            as name: ISO.`21320`.`1`.Name,
            metadata: ISO.`21320`.`1`.Metadata
        ) async throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination.Failure>) {
            do throws(ISO.`21320`.`1`.Archive.Failure<Never, Destination.Failure>) {
                try await add(path: name, data: data, compression: .disabled, metadata: metadata)
            } catch {
                switch error {
                case .destination(let error): throw .destination(error)
                case .archive(let error): throw .archive(error)
                case .directory: preconditionFailure("adding reads no archive")
                }
            }
        }

        private mutating func add(
            file path: File.Path,
            as name: ISO.`21320`.`1`.Name,
            compression: ISO.`21320`.`1`.Compression.Setting,
            metadata: ISO.`21320`.`1`.Metadata
        ) async throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination.Failure>) {
            let handle: File.Handle
            do throws(Kernel.File.Open.Error) {
                handle = try File.Handle.open(path, mode: .read)
            } catch {
                throw .open(path, error)
            }
            var reader = ISO.`21320`.`1`.Archive.Packing.Contents(handle)
            do throws(ISO.`21320`.`1`.Archive.Failure<Kernel.IO.Read.Error, Destination.Failure>) {
                try await add(path: name, from: &reader, compression: compression, metadata: metadata)
            } catch {
                switch error {
                case .source(let error): throw .read(path, error)
                case .destination(let error): throw .destination(error)
                case .archive(let error): throw .archive(error)
                case .directory: preconditionFailure("adding reads no archive")
                }
            }
            await reader.close()
        }
    }
#endif
