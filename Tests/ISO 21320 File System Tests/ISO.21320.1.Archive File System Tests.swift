#if FileSystem
    import Byte
    import File_System
    import File_System_Test_Support
    import Process
    import Stream
    import Synchronization
    import Testing

    import ISO_21320
    import ISO_21320_File_System

    enum `ISO.21320.1.Archive File System Tests` {}

    extension `ISO.21320.1.Archive File System Tests` {
        @Suite(.timeLimit(.minutes(5))) struct Test {
            @Suite(.timeLimit(.minutes(5))) struct Unit {}
            @Suite(.timeLimit(.minutes(5))) struct `Edge Case` {}
            @Suite(.timeLimit(.minutes(5))) struct Integration {}
        }

        typealias Archive = ISO.`21320`.`1`.Archive

        typealias Reason = Archive.Unpacking.Error<Archive.Disk.Error>

        final class Written: Sendable {
            // SAFETY: The test and the stream it handed over share these bytes, and a stream may write from any task.
            let bytes = Mutex<[Byte]>([])
        }

        struct Collecting: Stream.Writer {
            let written: Written

            mutating func write(_ piece: Span<Byte>) async throws(Never) {
                written.bytes.withLock { bytes in for index in piece.indices { bytes.append(piece[index]) } }
            }

            consuming func finish(_ piece: Span<Byte>, _ end: Void) async throws(Never) { await write(piece) }

            consuming func close() async {}
        }

        static let moment: Int64 = 1_700_000_000

        static func child(_ path: File.Path, _ name: String) throws -> File.Path {
            var path = path
            for part in name.split(separator: "/") {
                path = path.appending(try File.Path.Component(String(part)))
            }
            return path
        }

        static func write(_ text: String, to path: File.Path) throws {
            try File.System.Write.Streaming.write(text.utf8.map(Byte.init(bitPattern:)), to: path)
        }

        static func text(_ path: File.Path) throws -> String {
            String(decoding: try File.System.Read.Full.bytes(at: path).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        }

        static func info(_ path: File.Path) throws -> File.System.Metadata.Info {
            try File.System.Stat.info(at: path, links: .unfollowed)
        }

        static func names(_ folder: File.Path) throws -> [String] {
            try File.Directory(folder).walk().map { entry in
                let path = try #require(entry.validPath)
                return String(describing: try #require(path.route(from: folder)))
            }.sorted()
        }

        static func date(_ path: File.Path) throws {
            let instant = Time.Instant(secondsSinceUnixEpoch: moment)
            try Kernel.File.Times.set(access: instant, modification: instant, at: path.view, symbolicLink: .unfollowed)
        }

        static func tree(_ root: File.Path) throws {
            try File.System.Create.Directory.create(at: try child(root, "sub/deep"), intermediates: .created)
            try File.System.Create.Directory.create(at: try child(root, "empty"), intermediates: .created)
            try write("hello", to: child(root, "a.txt"))
            try write(String(repeating: "deflate me ", count: 20_000), to: child(root, "sub/deep/big.txt"))
            try write("#!/bin/sh\n", to: child(root, "sub/run.sh"))
            try write("grüße", to: child(root, "sub/Grüße-日本.txt"))
            try File.System.Metadata.Permissions.set(.init(rawValue: 0o750), at: child(root, "sub/run.sh"))
            try File.System.Metadata.Permissions.set(.init(rawValue: 0o700), at: child(root, "empty"))
            try File.System.Link.Symbolic.create(at: child(root, "link"), pointingTo: File.Path("sub/deep/big.txt"))
            for name in try names(root).reversed() { try date(child(root, name)) }
        }

        static func expect(same first: File.Path, as second: File.Path, linkTimes: Bool = true) throws {
            let listed = try names(first)
            #expect(try names(second) == listed)
            for name in listed {
                let one = try info(child(first, name))
                let other = try info(child(second, name))
                #expect(one.type == other.type, "\(name)")
                if linkTimes || one.type != .symbolicLink {
                    #expect(one.times.modification.seconds == other.times.modification.seconds, "\(name)")
                }
                if one.type != .symbolicLink { #expect(one.permissions == other.permissions, "\(name)") }
                if one.type == .regular { #expect(try text(child(first, name)) == text(child(second, name))) }
                if one.type == .symbolicLink {
                    #expect(
                        try File.System.Link.Read.Target.target(of: child(first, name))
                            == File.System.Link.Read.Target.target(of: child(second, name))
                    )
                }
            }
        }

        static func metadata(_ kind: ISO.`21320`.`1`.Mode.Kind, _ permissions: UInt16 = 0o644) throws -> ISO.`21320`.`1`.Metadata {
            ISO.`21320`.`1`.Metadata(
                timestamp: try ISO.`21320`.`1`.Timestamp(date: 0x0021, time: 0),
                mode: ISO.`21320`.`1`.Mode(kind: kind, permissions: permissions)
            )
        }

        enum Item {
            case file(String, String = "x")
            case link(String, String)
        }

        static func archive(_ items: [Item], at path: File.Path) throws {
            var archive = Archive()
            for item in items {
                switch item {
                case .file(let name, let content):
                    try archive.add(path: .init(name), content: content)

                case .link(let name, let target):
                    try archive.add(path: .init(name), content: target, metadata: metadata(.symbolicLink, 0o777))
                }
            }
            try File.System.Write.Streaming.write(archive.finalize().map(Byte.init(bitPattern:)), to: path)
        }

        static func refusal(
            _ items: [Item],
            options: Archive.Unpacking.Options = .init()
        ) async throws -> Reason? {
            try await File.Directory.temporary { directory in
                let root = directory.path
                try File.System.Create.Directory.create(at: child(root, "outside"))
                try write("kept", to: child(root, "outside/sentinel"))
                try archive(items, at: child(root, "hostile.zip"))
                let zip = try child(root, "hostile.zip")
                let out = try child(root, "out")
                var reason: Reason?
                do throws(Archive.Unpacking.Failure<Archive.Disk.Error>) {
                    try await Archive.unpack(zip, into: out, options: options)
                } catch {
                    reason = error.reason
                    #expect(error.written.isEmpty)
                }
                #expect(try names(root).filter { $0 != "out" } == ["hostile.zip", "outside", "outside/sentinel"])
                #expect(try text(child(root, "outside/sentinel")) == "kept")
                return reason
            }
        }

        static func isRefused(
            _ zip: File.Path,
            into out: File.Path,
            existing: Archive.Unpacking.Existing = .refused
        ) async -> Bool {
            do throws(Archive.Unpacking.Failure<Archive.Disk.Error>) {
                try await Archive.unpack(zip, into: out, options: .init(existing: existing))
                return false
            } catch {
                return true
            }
        }

        static func isPacked(_ tree: File.Path, into zip: File.Path) async -> Bool {
            do throws(Archive.Packing.Error<File.System.Write.Streaming.Error>) {
                try await Archive.pack(tree, into: zip)
                return true
            } catch {
                return false
            }
        }

        static func shell(_ script: String) throws {
            let output = try Process.Spawn.run(.init(executable: "sh", arguments: ["-c", script]))
            #expect(output.status == .exited(code: 0), "\(script)")
        }
    }

    extension `ISO.21320.1.Archive File System Tests`.Test.Unit {
        typealias Tests = `ISO.21320.1.Archive File System Tests`

        @Test func `a tree comes back with its times, permissions, links, empty folders and names`() async throws {
            try await File.Directory.temporary { directory in
                let tree = try Tests.child(directory.path, "tree")
                let out = try Tests.child(directory.path, "out")
                let zip = try Tests.child(directory.path, "tree.zip")
                try Tests.tree(tree)
                let names = try await Tests.Archive.pack(tree, into: zip)
                #expect(
                    names.map(\.rawValue) == [
                        "a.txt", "empty/", "link", "sub/", "sub/Grüße-日本.txt", "sub/deep/", "sub/deep/big.txt", "sub/run.sh",
                    ]
                )
                try await Tests.Archive.unpack(zip, into: out)
                try Tests.expect(same: tree, as: out)
            }
        }

        @Test func `the same tree gives the same bytes`() async throws {
            try await File.Directory.temporary { directory in
                let tree = try Tests.child(directory.path, "tree")
                try Tests.tree(tree)
                let first = try Tests.child(directory.path, "first.zip")
                let second = try Tests.child(directory.path, "second.zip")
                try await Tests.Archive.pack(tree, into: first)
                try await Tests.Archive.pack(tree, into: second)
                #expect(try File.System.Read.Full.bytes(at: first) == File.System.Read.Full.bytes(at: second))
            }
        }

        @Test func `a folder is added to an archive beside other entries`() async throws {
            try await File.Directory.temporary { directory in
                let tree = try Tests.child(directory.path, "tree")
                try Tests.tree(tree)
                let written = Tests.Written()
                var writer = Tests.Archive.Writer(Tests.Collecting(written: written))
                try await writer.add(path: "mimetype", data: Array("text".utf8), compression: .disabled)
                let names = try await writer.add(contentsOf: tree)
                try await writer.finish()
                let zip = try Tests.child(directory.path, "a.zip")
                try File.System.Write.Streaming.write(written.bytes.withLock { $0 }, to: zip)
                let out = try Tests.child(directory.path, "out")
                try await Tests.Archive.unpack(zip, into: out)
                #expect(names.count == 8)
                #expect(try Tests.names(out) == (Tests.names(tree) + ["mimetype"]).sorted())
                #expect(try Tests.text(Tests.child(out, "mimetype")) == "text")
                #expect(try Tests.text(Tests.child(out, "sub/deep/big.txt")) == Tests.text(Tests.child(tree, "sub/deep/big.txt")))
            }
        }

        @Test func `one file is packed under its own name`() async throws {
            try await File.Directory.temporary { directory in
                let file = try Tests.child(directory.path, "only.txt")
                try Tests.write("alone", to: file)
                let zip = try Tests.child(directory.path, "only.zip")
                #expect(try await Tests.Archive.pack(file, into: zip).map(\.rawValue) == ["only.txt"])
                let out = try Tests.child(directory.path, "out")
                try await Tests.Archive.unpack(zip, into: out)
                #expect(try Tests.text(Tests.child(out, "only.txt")) == "alone")
            }
        }

        @Test func `what is already there is refused, kept or replaced as asked`() async throws {
            try await File.Directory.temporary { directory in
                let zip = try Tests.child(directory.path, "a.zip")
                try Tests.archive([.file("first", "new"), .file("second", "new")], at: zip)
                let out = try Tests.child(directory.path, "out")
                try File.System.Create.Directory.create(at: out)
                let second = try Tests.child(out, "second")
                try Tests.write("old", to: second)

                #expect(await Tests.isRefused(zip, into: out))
                #expect(try Tests.names(out) == ["second"])
                #expect(try Tests.text(second) == "old")

                try await Tests.Archive.unpack(zip, into: out, options: .init(existing: .kept))
                #expect(try Tests.text(second) == "old")
                #expect(try Tests.text(Tests.child(out, "first")) == "new")

                try await Tests.Archive.unpack(zip, into: out, options: .init(existing: .replaced))
                #expect(try Tests.text(second) == "new")
                #expect(try Tests.names(out) == ["first", "second"])
            }
        }

        @Test func `an archive already at the path is not overwritten unless asked`() async throws {
            try await File.Directory.temporary { directory in
                let tree = try Tests.child(directory.path, "tree")
                try File.System.Create.Directory.create(at: tree)
                try Tests.write("x", to: Tests.child(tree, "x"))
                let zip = try Tests.child(directory.path, "a.zip")
                try Tests.write("old", to: zip)
                #expect(await !Tests.isPacked(tree, into: zip))
                #expect(try Tests.text(zip) == "old")
                #expect(try Tests.names(directory.path) == ["a.zip", "tree", "tree/x"])
                try await Tests.Archive.pack(tree, into: zip, options: .init(replaces: true))
                #expect(try File.System.Read.Full.bytes(at: zip).count > 3)
            }
        }

        @Test func `an archive inside the tree it replaces does not hold itself`() async throws {
            try await File.Directory.temporary { directory in
                try Tests.write("x", to: Tests.child(directory.path, "x"))
                let zip = try Tests.child(directory.path, "a.zip")
                try await Tests.Archive.pack(directory.path, into: zip)
                let names = try await Tests.Archive.pack(directory.path, into: zip, options: .init(replaces: true))
                #expect(names.map(\.rawValue) == ["x"])
            }
        }
    }

    extension `ISO.21320.1.Archive File System Tests`.Test.`Edge Case` {
        typealias Tests = `ISO.21320.1.Archive File System Tests`

        @Test(arguments: ["/absolute", "../up", "a/../../up", "a/..", "C:/drive", "c:drive", "a\\b", "..\\up", "./", ""])
        func `a name that could leave the folder is refused`(name: String) async throws {
            let reason = try await Tests.refusal([.file("fine"), .file(name)])
            guard case .name = reason else {
                Issue.record("\(name): \(String(describing: reason))")
                return
            }
        }

        @Test func `an entry through a link of the archive is refused`() async throws {
            let reason = try await Tests.refusal([.link("way", "."), .file("way/x")])
            guard case .throughLink = reason else {
                Issue.record("\(String(describing: reason))")
                return
            }
        }

        @Test func `an entry through a link already in the folder is refused`() async throws {
            try await File.Directory.temporary { directory in
                let root = directory.path
                try File.System.Create.Directory.create(at: Tests.child(root, "outside"))
                try File.System.Create.Directory.create(at: Tests.child(root, "out"))
                try File.System.Link.Symbolic.create(at: Tests.child(root, "out/way"), pointingTo: File.Path("../outside"))
                let zip = try Tests.child(root, "a.zip")
                try Tests.archive([.file("way/x")], at: zip)
                for existing in [Tests.Archive.Unpacking.Existing.refused, .kept, .replaced] {
                    let out = try Tests.child(root, "out")
                    #expect(await Tests.isRefused(zip, into: out, existing: existing))
                }
                #expect(try Tests.names(Tests.child(root, "outside")) == [])
            }
        }

        @Test(arguments: [
            [("up", "../outside")],
            [("root", "/etc")],
            [("here", "."), ("out", "here/..")],
            [("a/b/back", "../.."), ("escape", "a/b/back/..")],
            [("one", "two"), ("two", "one/x")],
        ])
        func `a link that leads out is refused`(links: [(String, String)]) async throws {
            let reason = try await Tests.refusal(links.map { .link($0.0, $0.1) })
            guard case .link = reason else {
                Issue.record("\(links): \(String(describing: reason))")
                return
            }
        }

        @Test func `a link that leads out is made when the caller asks`() async throws {
            try await File.Directory.temporary { directory in
                let zip = try Tests.child(directory.path, "a.zip")
                try Tests.archive([.link("up", "../elsewhere")], at: zip)
                let out = try Tests.child(directory.path, "out")
                try await Tests.Archive.unpack(zip, into: out, options: .init(links: .anywhere))
                let target = try File.System.Link.Read.Target.target(of: Tests.child(out, "up"))
                #expect(String(describing: target) == "../elsewhere")
                #expect(try Tests.names(directory.path) == ["a.zip", "out", "out/up"])
            }
        }

        @Test func `the number of entries, the size and the ratio are bounded`() async throws {
            let many = try await Tests.refusal([.file("a"), .file("b")], options: .init(limits: .init(entries: 1)))
            let large = try await Tests.refusal([.file("a", "12345"), .file("b", "67890")], options: .init(limits: .init(size: 9)))
            let packed = try await Tests.refusal(
                [.file("bomb", String(repeating: "0", count: 100_000))],
                options: .init(limits: .init(ratio: 100, exempt: 1000))
            )
            guard case .entries = many, case .size = large, case .ratio = packed else {
                Issue.record("\(String(describing: (many, large, packed)))")
                return
            }
        }

        @Test func `two entries of one name are refused, also in case where that is one name`() async throws {
            let same = try await Tests.refusal([.file("x"), .file("./x")])
            let cased = try await Tests.refusal([.file("Read.me"), .file("read.ME")], options: .init(names: .folded))
            let under = try await Tests.refusal([.file("a"), .file("a/b")])
            guard case .duplicate = same, case .duplicate = cased, case .duplicate = under else {
                Issue.record("\(String(describing: (same, cased, under)))")
                return
            }
        }

        @Test func `set-user and set-group bits are not taken from an archive`() async throws {
            try await File.Directory.temporary { directory in
                var archive = Tests.Archive()
                try archive.add(path: "s", content: "x", metadata: Tests.metadata(.file, 0o6755))
                let out = try Tests.child(directory.path, "out")
                let zip = try Tests.child(directory.path, "a.zip")
                try File.System.Write.Streaming.write(archive.finalize().map(Byte.init(bitPattern:)), to: zip)
                try await Tests.Archive.unpack(zip, into: out)
                #expect(try Tests.info(Tests.child(out, "s")).permissions.rawValue == 0o755)
            }
        }

        @Test func `a failure leaves no half-written file and says what was written`() async throws {
            try await File.Directory.temporary { directory in
                var archive = Tests.Archive()
                try archive.add(path: "good", content: "good", compression: .disabled)
                try archive.add(path: "bad", content: "DAMAGE", compression: .disabled)
                var bytes = archive.finalize()
                let at = try #require(bytes.indices.first { bytes[$0...].starts(with: Array("DAMAGE".utf8)) })
                bytes[at] ^= 1
                let zip = try Tests.child(directory.path, "a.zip")
                try File.System.Write.Streaming.write(bytes.map(Byte.init(bitPattern:)), to: zip)
                let out = try Tests.child(directory.path, "out")
                let good = try Tests.child(out, "good")
                do throws(Tests.Archive.Unpacking.Failure<Tests.Archive.Disk.Error>) {
                    try await Tests.Archive.unpack(zip, into: out)
                    Issue.record("unpacked a damaged entry")
                } catch {
                    #expect(error.written == [good])
                }
                #expect(try Tests.names(out) == ["good"])
            }
        }

        #if os(Linux)
            @Test func `a folder with a name that is not text is refused, not packed without it`() async throws {
                try await File.Directory.temporary { directory in
                    let tree = try Tests.child(directory.path, "tree")
                    try File.System.Create.Directory.create(at: tree)
                    try Tests.shell("touch \"\(tree)/$(printf '\\377')\"")
                    let zip = try Tests.child(directory.path, "a.zip")
                    do throws(Tests.Archive.Packing.Error<File.System.Write.Streaming.Error>) {
                        try await Tests.Archive.pack(tree, into: zip)
                        Issue.record("packed a folder with an unreadable name")
                    } catch {
                        guard case .listing = error else {
                            Issue.record("\(error)")
                            return
                        }
                    }
                    #expect(!File.System.Stat.exists(at: zip))
                }
            }
        #endif

        @Test func `a cancelled unpacking or packing leaves nothing`() async throws {
            try await File.Directory.temporary { directory in
                let zip = try Tests.child(directory.path, "a.zip")
                try Tests.archive([.file("x")], at: zip)
                let out = try Tests.child(directory.path, "out")
                let tree = try Tests.child(directory.path, "tree")
                try File.System.Create.Directory.create(at: tree)
                try Tests.write("x", to: Tests.child(tree, "x"))
                let other = try Tests.child(directory.path, "b.zip")
                let task = Task {
                    unsafe withUnsafeCurrentTask { unsafe $0?.cancel() }
                    #expect(await Tests.isRefused(zip, into: out))
                    #expect(await !Tests.isPacked(tree, into: other))
                }
                await task.value
                #expect(try Tests.names(directory.path) == ["a.zip", "out", "tree", "tree/x"])
            }
        }
    }

    #if !os(Windows)
        extension `ISO.21320.1.Archive File System Tests`.Test.Integration {
            typealias Tests = `ISO.21320.1.Archive File System Tests`

            static let hasInfoZIP =
                ["/usr/bin/zip", "/usr/bin/unzip", "/usr/local/bin/unzip"].filter { path in
                    guard let path = File.Path(checking: path) else { return false }
                    return File.System.Stat.exists(at: path)
                }.count >= 2

            @Test(.enabled(if: hasInfoZIP)) func `unzip unpacks what was packed`() async throws {
                try await File.Directory.temporary { directory in
                    let tree = try Tests.child(directory.path, "tree")
                    try Tests.tree(tree)
                    let zip = try Tests.child(directory.path, "tree.zip")
                    try await Tests.Archive.pack(tree, into: zip)
                    let out = try Tests.child(directory.path, "out")
                    try Tests.shell("unzip -q '\(zip)' -d '\(out)'")
                    try Tests.expect(same: tree, as: out, linkTimes: false)
                }
            }

            @Test(.enabled(if: hasInfoZIP)) func `what zip packed is unpacked`() async throws {
                try await File.Directory.temporary { directory in
                    let tree = try Tests.child(directory.path, "tree")
                    try Tests.tree(tree)
                    let zip = try Tests.child(directory.path, "tree.zip")
                    try Tests.shell("cd '\(tree)' && zip -q -r -y '\(zip)' .")
                    let out = try Tests.child(directory.path, "out")
                    try await Tests.Archive.unpack(zip, into: out)
                    try Tests.expect(same: tree, as: out)
                }
            }
        }
    #endif

    #if os(Windows)
        extension `ISO.21320.1.Archive File System Tests`.Test.Integration {
            typealias Tests = `ISO.21320.1.Archive File System Tests`

            @Test(arguments: ["C:\\absolute", "\\\\server\\share\\x", "\\rooted", "a\\..\\..\\up"])
            func `a Windows path is refused`(name: String) async throws {
                let reason = try await Tests.refusal([.file(name)])
                guard case .name = reason else {
                    Issue.record("\(name): \(String(describing: reason))")
                    return
                }
            }
        }
    #endif
#endif
