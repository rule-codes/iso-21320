import Byte
import Testing

@testable import ISO_21320

enum `ISO.21320.1.Entry Metadata Tests` {}

extension `ISO.21320.1.Entry Metadata Tests` {
    @Suite struct Test {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}
    }

    typealias Directory = ISO.`21320`.`1`.Archive.Directory

    static let noon = (date: UInt16(0x5865), time: UInt16(0x6CB5))

    static func bytes(_ text: String) -> [Byte] {
        text.utf8.map(Byte.init(bitPattern:))
    }

    static func byte(_ value: UInt8) -> Byte { Byte(bitPattern: value) }

    static func written(
        _ build: (inout ISO.`21320`.`1`.Archive) throws(ISO.`21320`.`1`.Archive.Error) -> Void
    ) throws(ISO.`21320`.`1`.Archive.Error) -> [Byte] {
        var archive = ISO.`21320`.`1`.Archive()
        try build(&archive)
        return archive.finalize().map(Byte.init(bitPattern:))
    }

    static func end(of bytes: [Byte]) throws(Directory.Error) -> ISO.`21320`.`1`.Archive.End {
        var listing = Directory.Listing(count: bytes.count)
        while let range = listing.wanted, listing.end.offset == 0 { try listing.take(Array(bytes[range])) }
        return listing.end
    }

    static func rewritten(_ directory: Directory) throws -> [Byte] {
        var archive = ISO.`21320`.`1`.Archive()
        for entry in directory.entries {
            try archive.add(
                path: entry.path,
                data: try directory.read(entry).map(\.underlying),
                metadata: try entry.metadata
            )
        }
        try archive.annotate(directory.comment)
        return archive.finalize().map(Byte.init(bitPattern:))
    }
}

extension `ISO.21320.1.Entry Metadata Tests`.Test.Unit {
    typealias Tests = `ISO.21320.1.Entry Metadata Tests`

    @Test func `the MS-DOS date and time of an Info-ZIP entry are read`() throws {
        let directory = try Tests.Directory(`ISO.21320.1.Fixtures`.info)
        let timestamp = try #require(directory.entries.first).timestamp
        #expect(timestamp.moment.date.year == 2024)
        #expect(timestamp.moment.date.month == .march)
        #expect(Int(timestamp.moment.date.day) == 5)
        #expect([timestamp.moment.hour.value, timestamp.moment.minute.value, timestamp.moment.second.value] == [13, 37, 42])
        #expect((timestamp.date, timestamp.time) == Tests.noon)
    }

    @Test func `the extended timestamp of an Info-ZIP entry is read in seconds since 1970`() throws {
        let directory = try Tests.Directory(`ISO.21320.1.Fixtures`.info)
        #expect(directory.entries.map(\.modified?.seconds) == [1_709_645_862, 1_709_645_862, 1_709_645_862])
    }

    @Test func `an entry without the extended timestamp has no instant`() throws {
        let directory = try Tests.Directory(`ISO.21320.1.Fixtures`.python)
        #expect(directory.entries.map(\.modified) == [nil])
    }

    @Test func `mode and kind come from the external attributes`() throws {
        let directory = try Tests.Directory(`ISO.21320.1.Fixtures`.info)
        #expect(directory.entries.map(\.path) == ["run.sh", "dir/", "link"])
        #expect(directory.entries.map(\.kind) == [.file, .directory, .symbolicLink])
        #expect(directory.entries.map(\.mode?.permissions) == [0o750, 0o755, 0o777])
        let link = try #require(directory.entries.last)
        #expect(try directory.read(link) == Tests.bytes("run.sh"))
    }

    @Test func `the comments of the entries and of the archive are read`() throws {
        let directory = try Tests.Directory(`ISO.21320.1.Fixtures`.info)
        #expect(directory.entries.map(\.comment) == ["entry one", "entry two", "entry three"])
        #expect(directory.comment == Tests.bytes("z"))
        let python = try Tests.Directory(`ISO.21320.1.Fixtures`.python)
        #expect(python.entries.map(\.comment) == ["note"])
        #expect(python.comment == Tests.bytes("about"))
    }

    @Test func `extra fields are kept as identifier and bytes`() throws {
        let python = try Tests.Directory(`ISO.21320.1.Fixtures`.python)
        #expect(python.entries.map(\.fields) == [[ISO.`21320`.`1`.Field(identifier: 0xCAFE, bytes: Tests.bytes("abc"))]])
        let info = try Tests.Directory(`ISO.21320.1.Fixtures`.info)
        #expect(info.entries.map { $0.fields.map(\.identifier) } == [[0x7875], [0x7875], [0x7875]])
    }

    @Test func `the 64-bit records of Python give the sizes, offsets and count`() throws {
        let directory = try Tests.Directory(`ISO.21320.1.Fixtures`.wide)
        #expect(directory.entries.map(\.path) == ["a.txt", "b.txt"])
        #expect(directory.entries.map(\.size) == [5, 6])
        #expect(try directory.read(try #require(directory.entries.last)) == Tests.bytes("second"))
    }

    @Test func `streamed archives with data descriptors are read, their local numbers left open`() throws {
        let info = try Tests.Directory(`ISO.21320.1.Fixtures`.stream)
        #expect(info.entries.map(\.kind) == [.other(0o010000)])
        #expect(try info.entries.map { try info.read($0) } == [Tests.bytes("streamed\n")])
        let python = try Tests.Directory(`ISO.21320.1.Fixtures`.streamWide)
        #expect(try python.entries.map { try python.read($0) } == [Tests.bytes("streamed wide")])
    }

    @Test func `sizes and offsets above 4 GB go into the 64-bit field and come back`() throws {
        let record = ISO.`21320`.`1`.Archive.Record(
            made: 0x032D,
            flags: 0,
            method: 8,
            time: 0,
            date: 0x0021,
            checksum: 7,
            compressed: 5_000_000_000,
            size: 6_000_000_000,
            offset: 7_000_000_000,
            hints: 1,
            attributes: 0,
            name: Tests.bytes("big"),
            comment: [],
            modified: nil,
            fields: []
        )
        var output: [UInt8] = []
        record.writeCentral(to: &output)
        var position = 0
        let read = try Tests.Directory.record(in: output.map(Byte.init(bitPattern:)), at: &position)
        #expect(read == record)
        #expect(position == output.count)
        #expect(Array(output[20..<28]) == [UInt8](repeating: 0xFF, count: 8))
    }

    @Test func `end records above 4 GB are written and read as 64-bit ones`() throws {
        let end = ISO.`21320`.`1`.Archive.End(count: 3, size: 200, offset: 5_000_000_000)
        var output: [UInt8] = []
        end.write(comment: [], to: &output)
        #expect(output.count == 56 + 20 + 22)
        let bytes = output.map(Byte.init(bitPattern:))
        var listing = Tests.Directory.Listing(count: 5_000_000_200 + bytes.count)
        try listing.take(bytes)
        #expect(listing.wanted == 5_000_000_200..<5_000_000_256)
        try listing.take(Array(bytes.prefix(56)))
        #expect(listing.wanted == 5_000_000_000..<5_000_000_200)
        #expect(listing.end == end)
    }

    @Test func `end records that fit stay the 32-bit ones`() {
        var output: [UInt8] = []
        ISO.`21320`.`1`.Archive.End(count: 65_534, size: 200, offset: 100).write(comment: [], to: &output)
        #expect(output.count == 22)
    }
}

extension `ISO.21320.1.Entry Metadata Tests`.Test.`Edge Case` {
    typealias Tests = `ISO.21320.1.Entry Metadata Tests`

    @Test(arguments: [(UInt16(0), UInt16(0)), (0x585F, 0), (0x5A1F, 0), (0x0021, 0xC000)])
    func `an impossible date or time is a typed error`(date: UInt16, time: UInt16) {
        #expect(throws: ISO.`21320`.`1`.Timestamp.Error.impossible(date: date, time: time)) {
            try ISO.`21320`.`1`.Timestamp(date: date, time: time)
        }
    }

    @Test func `an entry with an impossible date is still listed and read`() throws {
        var bytes = `ISO.21320.1.Fixtures`.python
        let central = try #require(Tests.Directory.integer(in: bytes, at: bytes.count - 11) as UInt32?)
        for offset in [10, 11, 12, 13] {
            bytes[offset] = Tests.byte(0)
            bytes[Int(central) + offset + 2] = Tests.byte(0)
        }
        let directory = try Tests.Directory(bytes)
        let entry = try #require(directory.entries.first)
        #expect(try directory.read(entry) == Tests.bytes("x"))
        #expect(throws: ISO.`21320`.`1`.Timestamp.Error.impossible(date: 0, time: 0)) { try entry.timestamp }
    }

    @Test func `a moment the MS-DOS form cannot state is refused`() {
        #expect(throws: ISO.`21320`.`1`.Timestamp.Error.year(1979)) {
            try ISO.`21320`.`1`.Timestamp(Calendar.Moment(year: 1979, month: .january, day: 1))
        }
        #expect(throws: ISO.`21320`.`1`.Timestamp.Error.precision) {
            try ISO.`21320`.`1`.Timestamp(Calendar.Moment(year: 2024, month: .january, day: 1, second: 1))
        }
    }

    @Test func `an instant outside 32 bits and a field the archive writes are refused`() throws {
        let timestamp = try ISO.`21320`.`1`.Timestamp(date: 0x0021, time: 0)
        var archive = ISO.`21320`.`1`.Archive()
        #expect(throws: ISO.`21320`.`1`.Archive.Error.modified(seconds: 3_000_000_000)) {
            try archive.add(
                path: "a",
                data: [],
                metadata: .init(timestamp: timestamp, modified: .init(secondsSinceUnixEpoch: 3_000_000_000))
            )
        }
        #expect(throws: ISO.`21320`.`1`.Archive.Error.field(identifier: 1)) {
            try archive.add(
                path: "a",
                data: [],
                metadata: .init(timestamp: timestamp, fields: [.init(identifier: 1, bytes: [])])
            )
        }
    }

    @Test func `an unmarked name that is UTF-8 gives that text`() throws {
        var bytes = try Tests.written { archive throws(ISO.`21320`.`1`.Archive.Error) in
            try archive.add(path: "é", data: [], compression: .disabled)
        }
        let central = try Tests.end(of: bytes).offset
        bytes[7] = Tests.byte(0)
        bytes[central + 9] = Tests.byte(0)
        #expect(try Tests.Directory(bytes).entries.map(\.path) == ["é"])
    }

    @Test func `an unmarked name in code page 437 is refused with its bytes`() throws {
        var bytes = `ISO.21320.1.Fixtures`.python
        let central = try Tests.end(of: bytes).offset
        bytes[30] = Tests.byte(0x82)
        bytes[central + 46] = Tests.byte(0x82)
        #expect(throws: Tests.Directory.Error.name([Tests.byte(0x82)] + Tests.bytes(".txt"))) {
            try Tests.Directory(bytes)
        }
    }

    @Test(arguments: [
        (30, Tests.Directory.Header.name), (8, .method), (10, .timestamp), (14, .checksum),
        (18, .compressedSize), (22, .size), (7, .flags),
    ])
    func `a local header that contradicts the directory is a typed error`(
        offset: Int,
        header: ISO.`21320`.`1`.Archive.Directory.Header
    ) {
        var bytes = `ISO.21320.1.Fixtures`.python
        bytes[offset] = Tests.byte(bytes[offset].underlying ^ 0x08)
        #expect(throws: Tests.Directory.Error.contradiction(path: "a.txt", header: header)) {
            try Tests.Directory(bytes)
        }
    }
}

extension `ISO.21320.1.Entry Metadata Tests`.Test.Integration {
    typealias Tests = `ISO.21320.1.Entry Metadata Tests`

    @Test(arguments: [`ISO.21320.1.Fixtures`.info, `ISO.21320.1.Fixtures`.python, `ISO.21320.1.Fixtures`.wide, `ISO.21320.1.Fixtures`.stream])
    func `an archive read, written and read again gives the same values`(bytes: [Byte]) throws {
        let first = try Tests.Directory(bytes)
        let second = try Tests.Directory(try Tests.rewritten(first))
        #expect(second.entries.map(\.path) == first.entries.map(\.path))
        #expect(try second.entries.map { try $0.metadata } == first.entries.map { try $0.metadata })
        #expect(second.entries.map(\.kind) == first.entries.map(\.kind))
        #expect(try second.entries.map { try second.read($0) } == first.entries.map { try first.read($0) })
        #expect(second.comment == first.comment)
    }

    @Test func `an archive of 65,536 entries is written with the 64-bit records and read`() throws {
        let bytes = try Tests.written { archive throws(ISO.`21320`.`1`.Archive.Error) in
            for index in (0..<65_536) {
                try archive.add(path: ISO.`21320`.`1`.Name("\(index)"), data: [], compression: .disabled)
            }
        }
        let end = try #require(Tests.Directory.ends(in: bytes).last)
        #expect(Tests.Directory.integer(in: bytes, at: end + 10) as UInt16? == .max)
        #expect(Tests.Directory.integer(in: bytes, at: end - 20) as UInt32? == 0x0706_4B50)
        let directory = try Tests.Directory(bytes)
        #expect(directory.entries.count == 65_536)
        #expect(directory.entries.last?.path == "65535")
    }
}
