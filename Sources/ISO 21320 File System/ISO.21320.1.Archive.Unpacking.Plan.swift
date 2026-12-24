#if FileSystem
    import File_System
    import ISO_21320
    internal import Path

    extension ISO.`21320`.`1`.Archive.Unpacking {

        struct Plan<Fault: Swift.Error> {
            let folder: File.Path
            let folded: Bool
            var items: [ISO.`21320`.`1`.Archive.Unpacking.Item] = []
            private var index: [ISO.`21320`.`1`.Archive.Unpacking.Key: Int] = [:]

            init(folder: File.Path, folded: Bool) {
                self.folder = folder
                self.folded = folded
            }
        }
    }

    extension ISO.`21320`.`1`.Archive.Unpacking.Plan {

        typealias Failure = ISO.`21320`.`1`.Archive.Unpacking.Error<Fault>

        func key(_ components: some Swift.Sequence<Swift.String>) -> ISO.`21320`.`1`.Archive.Unpacking.Key {
            ISO.`21320`.`1`.Archive.Unpacking.Key(components, folded: folded)
        }

        func path(_ components: some Swift.Sequence<Swift.String>, of name: ISO.`21320`.`1`.Name) throws(Failure) -> File.Path {
            var path = folder
            for component in components {
                let step: File.Path
                do throws(File.Path.Error) { step = try File.Path(component) } catch { throw .name(name) }
                do throws(Path.Containment.Error) { path = try path.appending(contained: step) } catch {
                    throw .name(name)
                }
            }
            return path
        }

        func found(at path: File.Path) throws(Failure) -> File.System.Metadata.Info? {
            do throws(Kernel.File.Stats.Error) {
                return try File.System.Stat.info(at: path, links: .unfollowed)
            } catch {
                if case .platform(let platform) = error, platform.code.isNotFound { return nil }
                throw .stat(path, error)
            }
        }

        mutating func take(_ taken: [ISO.`21320`.`1`.Archive.Unpacking.Item]) throws(Failure) {
            items = taken
            index = [:]
            for (position, item) in items.enumerated() {
                if let other = index.updateValue(position, forKey: key(item.components)) {
                    throw .duplicate(items[other].entry.path, item.entry.path)
                }
            }
            for item in items {
                for length in 1..<max(1, item.components.count) {
                    guard let other = index[key(item.components.prefix(length))] else { continue }
                    switch items[other].kind {
                    case .directory: continue
                    case .symbolicLink: throw .throughLink(item.entry.path)
                    default: throw .duplicate(items[other].entry.path, item.entry.path)
                    }
                }
            }
        }

        func present(
            _ existing: ISO.`21320`.`1`.Archive.Unpacking.Existing
        ) throws(Failure) -> [ISO.`21320`.`1`.Archive.Unpacking.Item] {
            var made: [ISO.`21320`.`1`.Archive.Unpacking.Item] = []
            for item in items {
                if try isMade(item, existing) { made.append(item) }
            }
            return made
        }

        private func isMade(
            _ item: ISO.`21320`.`1`.Archive.Unpacking.Item,
            _ existing: ISO.`21320`.`1`.Archive.Unpacking.Existing
        ) throws(Failure) -> Bool {
            let name = item.entry.path
            for length in 1..<max(1, item.components.count) {
                let ancestor = try path(item.components.prefix(length), of: name)
                guard let info = try found(at: ancestor) else { return true }
                switch info.type {
                case .directory: continue
                case .symbolicLink: throw .throughLink(name)

                default:
                    if existing == .kept { return false }
                    throw .exists(ancestor)
                }
            }
            let destination = try path(item.components, of: name)
            guard let info = try found(at: destination) else { return true }
            if item.kind == .directory && info.type == .directory { return true }
            switch existing {
            case .refused: throw .exists(destination)
            case .kept: return false

            case .replaced:
                guard info.type != .directory else { throw .exists(destination) }
                return true
            }
        }

        func confine(_ item: ISO.`21320`.`1`.Archive.Unpacking.Item) throws(Failure) {
            let name = item.entry.path
            var stack = Array(item.components.dropLast())
            var pending = ArraySlice(try parts(of: item.target, name))
            var hops = 0
            while let part = pending.popFirst() {
                if part == "." { continue }
                if part == ".." {
                    guard stack.popLast() != nil else { throw .link(name) }
                    continue
                }
                stack.append(part)
                guard let target = try link(at: stack, name) else { continue }
                hops += 1
                guard hops <= 40 else { throw .link(name) }
                stack.removeLast()
                pending = ArraySlice(try parts(of: target, name) + pending)
            }
        }

        private func parts(of target: Swift.String, _ name: ISO.`21320`.`1`.Name) throws(Failure) -> [Swift.String] {
            let units = target.utf8
            guard !units.isEmpty, units.first != UInt8(ascii: "/"), units.first != UInt8(ascii: "\\"),
                !units.contains(0), !ISO.`21320`.`1`.Archive.Unpacking.Item.isDrive(target)
            else { throw .link(name) }
            #if os(Windows)
                let parts = units.split { $0 == UInt8(ascii: "/") || $0 == UInt8(ascii: "\\") }
            #else
                let parts = units.split(separator: UInt8(ascii: "/"))
            #endif
            return parts.map { Swift.String(decoding: $0, as: UTF8.self) }
        }

        private func link(at components: [Swift.String], _ name: ISO.`21320`.`1`.Name) throws(Failure) -> Swift.String? {
            if let position = index[key(components)] {
                return items[position].kind == .symbolicLink ? items[position].target : nil
            }
            let current: File.Path
            let info: File.System.Metadata.Info?
            do throws(Failure) {
                current = try path(components, of: name)
                info = try found(at: current)
            } catch {
                return nil
            }
            guard info?.type == .symbolicLink else { return nil }
            do throws(File.System.Link.Read.Target.Error) {
                return Swift.String(try File.System.Link.Read.Target.target(of: current))
            } catch {
                throw .link(name)
            }
        }
    }
#endif
