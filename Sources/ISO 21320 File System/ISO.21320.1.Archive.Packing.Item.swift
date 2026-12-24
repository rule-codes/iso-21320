#if FileSystem
    import Calendar_Gregorian
    import File_System
    import ISO_21320
    internal import Path
    import Time

    extension ISO.`21320`.`1`.Archive.Packing {

        struct Item {
            let path: File.Path
            let name: Swift.String
            let kind: ISO.`21320`.`1`.Mode.Kind
            let info: File.System.Metadata.Info
        }
    }

    extension ISO.`21320`.`1`.Archive.Packing.Item {

        var metadata: ISO.`21320`.`1`.Metadata {
            get throws(ISO.`21320`.`1`.Archive.Error) {
                let seconds = info.times.modification.seconds
                let held = min(max(seconds, 315_532_800), 4_354_819_198)
                let instant = Time.Instant(secondsSinceUnixEpoch: held - held & 1)
                let timestamp: ISO.`21320`.`1`.Timestamp
                do throws(ISO.`21320`.`1`.Timestamp.Error) {
                    timestamp = try ISO.`21320`.`1`.Timestamp(Calendar.Moment<Calendar.Gregorian.Date>(instant))
                } catch {
                    throw .timestamp(error)
                }
                return ISO.`21320`.`1`.Metadata(
                    timestamp: timestamp,
                    modified: Int32(exactly: seconds).map { _ in Time.Instant(secondsSinceUnixEpoch: seconds) },
                    mode: ISO.`21320`.`1`.Mode(kind: kind, of: info.permissions)
                )
            }
        }

        static func all<Destination: Swift.Error>(
            of root: File.Path,
            except excluded: File.System.Metadata.Info?,
            failing _: Destination.Type
        ) throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination>) -> [Self] {
            var items: [Self] = []
            let info = try information(at: root, failing: Destination.self)
            guard info.type == .directory else {
                guard let last = root.lastComponent else { throw .unsupported(root) }
                return [try item(at: root, name: Swift.String(describing: last), info: info, failing: Destination.self)]
            }
            let entries: [File.Directory.Entry]
            do throws(File.Directory.Walk.Error) {
                entries = try File.Directory(root).walk(
                    options: File.Directory.Walk.Options(onUndecodable: { _ in .stopAndThrow })
                )
            } catch {
                throw .listing(error)
            }
            for entry in entries {
                guard let path = entry.validPath, let route = path.route(from: root) else {
                    throw .unsupported(root)
                }
                let info = try information(at: path, failing: Destination.self)
                if let excluded, excluded.inode == info.inode, excluded.device == info.device { continue }
                #if os(Windows)
                    let name = Swift.String(route).split(separator: "\\").joined(separator: "/")
                #else
                    let name = Swift.String(route)
                #endif
                items.append(try item(at: path, name: name, info: info, failing: Destination.self))
            }
            return items.sorted { $0.name.utf8.lexicographicallyPrecedes($1.name.utf8) }
        }

        private static func information<Destination: Swift.Error>(
            at path: File.Path,
            failing _: Destination.Type
        ) throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination>) -> File.System.Metadata.Info {
            do throws(Kernel.File.Stats.Error) {
                return try File.System.Stat.info(at: path, links: .unfollowed)
            } catch {
                throw .stat(path, error)
            }
        }

        private static func item<Destination: Swift.Error>(
            at path: File.Path,
            name: Swift.String,
            info: File.System.Metadata.Info,
            failing _: Destination.Type
        ) throws(ISO.`21320`.`1`.Archive.Packing.Error<Destination>) -> Self {
            guard !name.utf8.contains(UInt8(ascii: "\\")), name.utf8.dropFirst().first != UInt8(ascii: ":") else {
                throw .unsupported(path)
            }
            let kind: ISO.`21320`.`1`.Mode.Kind
            switch info.type {
            case .regular: kind = .file
            case .directory: kind = .directory
            case .symbolicLink: kind = .symbolicLink
            default: throw .unsupported(path)
            }
            return Self(path: path, name: kind == .directory ? name + "/" : name, kind: kind, info: info)
        }
    }
#endif
