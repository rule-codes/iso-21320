#if FileSystem
    public import File_System
    public import ISO_21320
    internal import _Concurrency

    extension ISO.`21320`.`1`.Archive {

        @discardableResult
        public static func pack(
            _ root: File.Path,
            into archive: File.Path,
            options: Packing.Options = Packing.Options()
        ) async throws(Packing.Error<File.System.Write.Streaming.Error>) -> [ISO.`21320`.`1`.Name] {
            let previous: File.System.Metadata.Info?
            do throws(Kernel.File.Stats.Error) {
                previous = try File.System.Stat.info(at: archive, links: .unfollowed)
            } catch {
                previous = nil
            }
            let items: [Packing.Item] = try Packing.Item.all(
                of: root,
                except: previous,
                failing: File.System.Write.Streaming.Error.self
            )
            let context: File.System.Write.Streaming.Context
            do throws(File.System.Write.Streaming.Error) {
                context = try File.System.Write.Streaming.open(
                    path: archive,
                    options: File.System.Write.Streaming.Options(
                        commit: .atomic(.init(strategy: options.replaces ? .replaceExisting : .noClobber))
                    )
                )
            } catch {
                throw .destination(error)
            }
            var writer = Writer(Packing.Output(context: context))
            let names: [ISO.`21320`.`1`.Name]
            do throws(Packing.Error<File.System.Write.Streaming.Error>) {
                names = try await writer.add(items, compression: options.compression)
            } catch {
                await writer.close()
                throw error
            }
            do throws(Failure<Never, File.System.Write.Streaming.Error>) {
                try await writer.finish()
            } catch {
                switch error {
                case .destination(let error): throw .destination(error)
                case .archive(let error): throw .archive(error)
                case .directory: preconditionFailure("finishing reads no archive")
                }
            }
            return names
        }
    }
#endif
