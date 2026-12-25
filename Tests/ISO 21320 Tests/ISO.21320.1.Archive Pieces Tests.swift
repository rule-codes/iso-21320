import Stream
import Synchronization
import Testing

@testable import ISO_21320

enum `ISO.21320.1.Archive Pieces Tests` {}

extension `ISO.21320.1.Archive Pieces Tests` {
    @Suite(.timeLimit(.minutes(1))) struct Test {
        @Suite(.timeLimit(.minutes(1))) struct Unit {}
        @Suite(.timeLimit(.minutes(1))) struct `Edge Case` {}
        @Suite(.timeLimit(.minutes(1))) struct Integration {}
    }

    typealias Archive = ISO.`21320`.`1`.Archive

    typealias Failure = Archive.Failure<Fault, Fault>

    static func bytes(_ text: String) -> [Byte] { text.utf8.map(Byte.init(bitPattern:)) }

    static let noise: [Byte] = (0..<200_000).map { Byte(bitPattern: UInt8(truncatingIfNeeded: ($0 &* 2_654_435_761) >> 13)) }

    static func source(
        _ bytes: [Byte],
        piece: Int = .max,
        trace: Trace = Trace()
    ) async throws -> Archive.Source<Fault> {
        try await Archive.Source(count: Cardinal(UInt(bytes.count))) { position, output throws(Fault) in
            let count = min(piece, output.freeCapacity, bytes.count - position)
            for index in position..<position + count { output.append(bytes[index]) }
            trace.state.withLock { $0.reads.append(position..<position + count) }
        }
    }

    static func contents(
        _ reader: consuming some Stream.Reader,
        capacity: Int = 1000
    ) async throws -> [Byte] {
        var bytes: [Byte] = []
        var isEnded = false
        while !isEnded {
            let read = try await [Byte].filled(capacity: capacity) { output in try await reader.read(into: &output) }
            bytes += read.bytes
            isEnded = read.value != nil
        }
        return bytes
    }

    static func three() throws -> [Byte] {
        var archive = Archive()
        try archive.add(path: "a.txt", content: String(repeating: "first ", count: 100))
        try archive.add(path: "b.bin", data: noise.map(\.underlying), compression: .disabled)
        try archive.add(path: "c.txt", content: "third", compression: .disabled)
        try archive.annotate(bytes("remark"))
        return archive.finalize().map(Byte.init(bitPattern:))
    }

    static func changed(
        _ old: [Byte],
        to destination: Appended
    ) async throws {
        let source = try await source(old)
        var writer = Archive.Writer(destination)
        for entry in source.entries where entry.path != "c.txt" {
            guard entry.path == "a.txt" else {
                try await writer.copy(entry, from: source)
                continue
            }
            try await writer.add(path: entry.path, data: Array("replaced".utf8))
        }
        var reader = Pieces(rest: noise[...], piece: 999)
        try await writer.add(path: "new.bin", from: &reader)
        try await writer.finish(comment: source.comment)
    }
}

extension `ISO.21320.1.Archive Pieces Tests`.Test.Unit {
    typealias Tests = `ISO.21320.1.Archive Pieces Tests`

    @Test func `listing reads the end and the directory and no entry`() async throws {
        let bytes = try Tests.three()
        let trace = Trace()
        let source = try await Tests.source(bytes, trace: trace)
        let end = try #require(Tests.Archive.Directory.ends(in: bytes).last)
        let start = Int(try #require(Tests.Archive.Directory.integer(in: bytes, at: end + 16) as UInt32?))
        #expect(source.entries.map(\.path) == ["a.txt", "b.bin", "c.txt"])
        #expect(source.comment == Tests.bytes("remark"))
        #expect(trace.reads == [bytes.count - 98..<bytes.count, start..<end])
    }

    @Test func `an entry comes in pieces, and only its own bytes are read`() async throws {
        let bytes = try Tests.three()
        let trace = Trace()
        let source = try await Tests.source(bytes, trace: trace)
        trace.forget()
        let entry = try #require(source.entries.first { $0.path == "b.bin" })
        #expect(try await Tests.contents(source.read(entry)) == Tests.noise)
        #expect(trace.reads.allSatisfy { $0.count <= 65_536 })
        #expect(trace.reads.map(\.count).reduce(0, +) == 30 + 35 + Tests.noise.count)
    }

    @Test func `an entry of unknown size gets a data descriptor and 64-bit local numbers`() async throws {
        for compression in [ISO.`21320`.`1`.Compression.Setting.enabled, .disabled] {
            let output = Trace()
            var writer = Tests.Archive.Writer(Appended(trace: output))
            var reader = Pieces(rest: Tests.noise[...], piece: 70_000)
            try await writer.add(path: "n", from: &reader, compression: compression)
            var empty = Pieces(rest: [], piece: 1)
            try await writer.add(path: "e", from: &empty, compression: compression)
            try await writer.finish()
            let bytes = output.bytes
            #expect(Tests.Archive.Directory.integer(in: bytes, at: 6) as UInt16? == 0x0008)
            #expect(Tests.Archive.Directory.integer(in: bytes, at: 18) as UInt64? == .max)
            let directory = try Tests.Archive.Directory(bytes)
            #expect(try directory.entries.map { try directory.read($0) } == [Tests.noise, []])
            let source = try await Tests.source(bytes)
            for entry in source.entries {
                #expect(try await Tests.contents(source.read(entry)) == directory.read(entry))
            }
        }
    }

    @Test func `offsets after an entry above 4 GB are kept`() {
        var layout = Tests.Archive.Layout()
        var output: [UInt8] = []
        let record = Tests.Archive.Record(
            made: 0x031E,
            flags: 0,
            method: 0,
            time: 0,
            date: 0x0021,
            checksum: 0,
            compressed: 5_000_000_000,
            size: 5_000_000_000,
            offset: 0,
            hints: 0,
            attributes: 0,
            name: Tests.bytes("a"),
            comment: [],
            modified: nil,
            fields: []
        )
        layout.place(record, fields: [], in: &output)
        #expect(output.count == 51)
        layout.place(record, fields: [], in: &output)
        #expect(layout.records.map(\.offset) == [0, 5_000_000_051])
        #expect(layout.end(size: 1).isWide)
    }

    @Test func `entries of an archive in memory are copied without inflating them`() throws {
        let old = try Tests.Archive.Directory(try Tests.three())
        var archive = Tests.Archive()
        for entry in old.entries where entry.path != "b.bin" { try archive.copy(entry, from: old) }
        let new = try Tests.Archive.Directory(archive.finalize().map(Byte.init(bitPattern:)))
        #expect(new.entries.map(\.path) == ["a.txt", "c.txt"])
        #expect(new.entries.map(\.compression) == [.deflate, .stored])
        #expect(try new.read(new.entries[0]) == old.read(old.entries[0]))
        #expect(throws: Tests.Archive.Failure<Never, Never>.self) {
            var empty = Tests.Archive()
            try empty.copy(old.entries[1], from: new)
        }
    }
}

extension `ISO.21320.1.Archive Pieces Tests`.Test.`Edge Case` {
    typealias Tests = `ISO.21320.1.Archive Pieces Tests`

    @Test func `a comment longer than the first read is found`() async throws {
        for length in [60, 80, 5000, 65_535] {
            var archive = Tests.Archive()
            try archive.add(path: "a", content: "x")
            let comment = [Byte](repeating: Byte(bitPattern: 0x20), count: length)
            try archive.annotate(comment)
            let source = try await Tests.source(archive.finalize().map(Byte.init(bitPattern:)))
            #expect(source.comment == comment)
            #expect(source.entries.map(\.path) == ["a"])
        }
    }

    @Test func `the directory is parsed across pieces`() async throws {
        var archive = Tests.Archive()
        let names = (0..<5000).map { ISO.`21320`.`1`.Name("folder/\($0).txt") }
        for name in names { try archive.add(path: name, data: []) }
        let source = try await Tests.source(archive.finalize().map(Byte.init(bitPattern:)))
        #expect(source.entries.map(\.path) == names)
    }

    @Test func `the checksum is judged at the end`() async throws {
        var bytes = try Tests.three()
        let whole = try Tests.Archive.Directory(bytes)
        let range = try whole.local(whole.entries[1]).data
        bytes[range.upperBound - 1] = Byte(bitPattern: bytes[range.upperBound - 1].underlying ^ 1)
        let source = try await Tests.source(bytes)
        var reader = try await source.read(source.entries[1])
        var given = 0
        await #expect(throws: Tests.Archive.Failure<Fault, Never>.self) {
            var isEnded = false
            while !isEnded {
                let read = try await [Byte].filled(capacity: 4096) { output in try await reader.read(into: &output) }
                given += read.bytes.count
                isEnded = read.value != nil
            }
        }
        #expect(given == Tests.noise.count)
    }

    @Test func `an entry over the limit is refused before it is read`() async throws {
        let bytes = try Tests.three()
        let refused = Tests.Archive.Directory.Error.limit(path: "b.bin", size: 200_000)
        let source = try await Tests.source(bytes)
        await #expect(throws: Tests.Archive.Failure<Fault, Never>.directory(refused)) {
            _ = try await source.read(source.entries[1], limit: 199_999)
        }
        let directory = try Tests.Archive.Directory(bytes)
        #expect(throws: refused) { try directory.read(directory.entries[1], limit: 199_999) }
        #expect(try directory.read(directory.entries[1], limit: 200_000) == Tests.noise)
    }

    @Test func `an entry that says a small size and gives a large one is stopped early`() async throws {
        var archive = Tests.Archive()
        try archive.add(path: "zeros", data: [UInt8](repeating: 0, count: 10_000_000))
        var bytes = archive.finalize().map(Byte.init(bitPattern:))
        let central = try `ISO.21320.1.Entry Metadata Tests`.end(of: bytes).offset
        for (index, byte) in [UInt8(10), 0, 0, 0].enumerated() {
            bytes[22 + index] = Byte(bitPattern: byte)
            bytes[central + 24 + index] = Byte(bitPattern: byte)
        }
        let trace = Trace()
        let source = try await Tests.source(bytes, trace: trace)
        trace.forget()
        var reader = try await source.read(source.entries[0], limit: 10)
        for _ in 0..<2 {
            do throws(Tests.Archive.Failure<Fault, Never>) {
                _ = try await [Byte].filled(capacity: 10) { output throws(Tests.Archive.Failure<Fault, Never>) in
                    try await reader.read(into: &output)
                }
                Issue.record("the entry was given")
            } catch {
                guard case .directory(.size(expected: 10, let found)) = error else {
                    Issue.record("\(error)")
                    return
                }
                #expect(found < 5_000_000)
            }
        }
        #expect(trace.reads.count == 3)
    }

    @Test func `a reader closed before its end leaves the source readable`() async throws {
        let source = try await Tests.source(try Tests.three())
        var reader = try await source.read(source.entries[1])
        let first = try await [Byte].filled(capacity: 100) { output in try await reader.read(into: &output) }
        #expect(first.bytes == Array(Tests.noise.prefix(100)))
        await reader.close()
        #expect(try await Tests.contents(source.read(source.entries[1])) == Tests.noise)
    }

    @Test func `a damaged record is not copied, and the archive goes on`() async throws {
        var bytes = try Tests.three()
        bytes[0] = Byte(bitPattern: 0)
        let source = try await Tests.source(bytes)
        let output = Trace()
        var writer = Tests.Archive.Writer(Appended(trace: output))
        do throws(Tests.Failure) {
            try await writer.copy(source.entries[0], from: source)
            Issue.record("the damaged record was copied")
        } catch {
            guard case .directory(.signature) = error else {
                Issue.record("\(error)")
                return
            }
        }
        #expect(output.bytes.isEmpty)
        try await writer.copy(source.entries[2], from: source)
        try await writer.finish()
        #expect(try Tests.Archive.Directory(output.bytes).entries.map(\.path) == ["c.txt"])
    }

    @Test func `a source that fails while an entry is copied is a typed error`() async throws {
        let bytes = try Tests.three()
        let source = try await Tests.Archive.Source(count: Cardinal(UInt(bytes.count))) { position, output throws(Fault) in
            guard position > 0 else { throw .refused }
            for index in position..<position + min(output.freeCapacity, bytes.count - position) { output.append(bytes[index]) }
        }
        var writer = Tests.Archive.Writer(Appended(trace: Trace()))
        await #expect(throws: Tests.Failure.source(.refused)) { try await writer.copy(source.entries[0], from: source) }
    }

    @Test func `a directory longer than one piece is written whole`() async throws {
        let output = Trace()
        var writer = Tests.Archive.Writer(Appended(trace: output))
        let names = (0..<2000).map { ISO.`21320`.`1`.Name("folder/\($0).txt") }
        for name in names { try await writer.add(path: name, data: []) }
        try await writer.finish()
        #expect(try Tests.Archive.Directory(output.bytes).entries.map(\.path) == names)
    }

    @Test func `a source that ends early or fails is a typed error`() async throws {
        await #expect(throws: Tests.Archive.Failure<Fault, Never>.directory(.truncated)) {
            _ = try await Tests.Archive.Source(count: 100) { _, _ throws(Fault) in }
        }
        await #expect(throws: Tests.Archive.Failure<Fault, Never>.source(.refused)) {
            _ = try await Tests.Archive.Source(count: 100) { _, _ throws(Fault) in throw .refused }
        }
    }

    @Test func `after a reader that fails, the archive takes nothing more`() async throws {
        let output = Trace()
        var writer = Tests.Archive.Writer(Appended(trace: output))
        var reader = Pieces(rest: Tests.noise[...], piece: 1000, isCut: true)
        await #expect(throws: Tests.Failure.source(.refused)) { try await writer.add(path: "a", from: &reader) }
        await #expect(throws: Tests.Archive.Failure<Never, Fault>.archive(.unfinished)) {
            try await writer.add(path: "b", data: [])
        }
        do throws(Tests.Archive.Failure<Never, Fault>) {
            try await writer.finish()
            Issue.record("the archive was finished")
        } catch {
            #expect(error == .archive(.unfinished))
        }
        #expect(throws: Tests.Archive.Directory.Error.unterminated) { try Tests.Archive.Directory(output.bytes) }
    }

    @Test func `a refused path writes nothing and the archive goes on`() async throws {
        let output = Trace()
        var writer = Tests.Archive.Writer(Appended(trace: output))
        await #expect(throws: Tests.Archive.Failure<Never, Fault>.archive(.path(length: 65_536))) {
            try await writer.add(path: ISO.`21320`.`1`.Name(String(repeating: "a", count: 65_536)), data: [])
        }
        #expect(output.bytes.isEmpty)
        try await writer.add(path: "b", data: [1])
        try await writer.finish()
        #expect(try Tests.Archive.Directory(output.bytes).entries.map(\.path) == ["b"])
    }
}

extension `ISO.21320.1.Archive Pieces Tests`.Test.Integration {
    typealias Tests = `ISO.21320.1.Archive Pieces Tests`

    @Test(arguments: [
        `ISO.21320.1.Fixtures`.info, `ISO.21320.1.Fixtures`.python, `ISO.21320.1.Fixtures`.wide,
        `ISO.21320.1.Fixtures`.stream, `ISO.21320.1.Fixtures`.streamWide,
        `ISO.21320.1.Archive.Directory Tests`.Test.ditto,
    ])
    func `an archive read whole and in pieces gives the same entries, also copied`(bytes: [Byte]) async throws {
        let whole = try Tests.Archive.Directory(bytes)
        let source = try await Tests.source(bytes, piece: 7)
        #expect(source.entries == whole.entries)
        #expect(source.comment == whole.comment)
        let output = Trace()
        var writer = Tests.Archive.Writer(Appended(trace: output))
        for entry in source.entries {
            #expect(try await Tests.contents(source.read(entry), capacity: 3) == whole.read(entry))
            try await writer.copy(entry, from: source)
        }
        try await writer.finish(comment: source.comment)
        let copy = try Tests.Archive.Directory(output.bytes)
        #expect(copy.comment == whole.comment)
        #expect(try copy.entries.map { try $0.metadata } == whole.entries.map { try $0.metadata })
        for (new, old) in zip(copy.entries, whole.entries) {
            #expect(new.path == old.path)
            #expect(try copy.local(new).fields == whole.local(old).fields)
            #expect(try copy.bytes[copy.local(new).data] == whole.bytes[whole.local(old).data])
        }
    }

    @Test func `an entry is replaced, one removed, one added, and the others keep their stored bytes`() async throws {
        let old = try Tests.three()
        let output = Trace()
        try await Tests.changed(old, to: Appended(trace: output))
        let before = try Tests.Archive.Directory(old)
        let after = try Tests.Archive.Directory(output.bytes)
        #expect(after.entries.map(\.path) == ["a.txt", "b.bin", "new.bin"])
        #expect(try after.read(after.entries[0]) == Tests.bytes("replaced"))
        #expect(try after.read(after.entries[2]) == Tests.noise)
        #expect(try after.bytes[after.local(after.entries[1]).data] == before.bytes[before.local(before.entries[1]).data])
    }

    @Test func `a failure at every write leaves the old archive readable and the new one unfinished`() async throws {
        let old = try Tests.three()
        var allowed = 0
        var isFinished = false
        while !isFinished {
            let output = Trace()
            do {
                try await Tests.changed(old, to: Appended(trace: output, allowed: allowed))
                isFinished = true
            } catch {
                #expect(throws: Tests.Archive.Directory.Error.unterminated) { try Tests.Archive.Directory(output.bytes) }
                let kept = try Tests.Archive.Directory(old)
                #expect(try kept.read(kept.entries[1]) == Tests.noise)
            }
            allowed += 1
        }
        #expect(allowed > 10)
    }
}
