import Byte

extension ISO.`21320`.`1`.Archive.Directory {

    struct Listing {
        let count: Int
        private(set) var wanted: Range<Int>?
        private(set) var entries: [ISO.`21320`.`1`.Archive.Directory.Entry] = []
        private(set) var comment: [Byte] = []
        private(set) var end = ISO.`21320`.`1`.Archive.End(count: 0, size: 0, offset: 0)
        private var step = Step.tail
        private var rest: [Byte] = []

        init(count: Int) {
            self.count = count
            self.wanted = max(0, count - Self.tail.short)..<count
        }
    }
}

extension ISO.`21320`.`1`.Archive.Directory.Listing {

    private typealias Directory = ISO.`21320`.`1`.Archive.Directory

    private enum Step { case tail, wide, records }

    static let piece = 1 << 16

    static let tail = (
        short: Directory.length.wide + Directory.length.locator + Directory.length.end,
        long: Directory.length.locator + Directory.length.end + Int(UInt16.max)
    )

    mutating func take(_ bytes: [Byte]) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        guard let range = wanted else { return }
        switch step {
        case .tail: try takeTail(bytes, isShort: range.lowerBound > max(0, count - Self.tail.long))
        case .wide: try takeWide(bytes)
        case .records: try takeRecords(bytes, to: range.upperBound)
        }
    }

    // SOURCE: PKWARE APPNOTE 4.3.15 and 4.3.16, the end record and the ZIP64 locator, read.
    private mutating func takeTail(_ tail: [Byte], isShort: Bool) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        let ends = Directory.ends(in: tail)
        if isShort, ends.exact.map({ $0 < Directory.length.locator }) ?? true {
            wanted = max(0, count - Self.tail.long)..<count
            return
        }
        guard let position = ends.last else { throw .unterminated }
        let commentLength: UInt16 = try Directory.field(in: tail, at: position + 20)
        comment = try Directory.slice(of: tail, at: position + Directory.length.end, count: Int(commentLength))
        let disk: UInt16 = try Directory.field(in: tail, at: position + 4)
        let count: UInt16 = try Directory.field(in: tail, at: position + 10)
        let size: UInt32 = try Directory.field(in: tail, at: position + 12)
        let offset: UInt32 = try Directory.field(in: tail, at: position + 16)
        let locator = position - Directory.length.locator
        let isDeferred = disk == .max || count == .max || size == .max || offset == .max
        guard isDeferred, Directory.integer(in: tail, at: locator) as UInt32? == Directory.signature.locator else {
            guard disk == 0 else { throw .disks }
            return try open(
                ISO.`21320`.`1`.Archive.End(
                    count: Int(count),
                    size: try Directory.position(size),
                    offset: try Directory.position(offset)
                )
            )
        }
        let disks: UInt32 = try Directory.field(in: tail, at: locator + 16)
        guard disks <= 1 else { throw .disks }
        let record = try Directory.position(try Directory.field(in: tail, at: locator + 8) as UInt64)
        guard record <= self.count - Directory.length.wide else { throw .truncated }
        step = .wide
        wanted = record..<record + Directory.length.wide
    }

    // SOURCE: PKWARE APPNOTE 4.3.14, the ZIP64 end of central directory record, read.
    private mutating func takeWide(_ record: [Byte]) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        let found: UInt32 = try Directory.field(in: record, at: 0)
        guard found == Directory.signature.wide else {
            throw .signature(expected: Directory.signature.wide, found: found)
        }
        try open(
            ISO.`21320`.`1`.Archive.End(
                count: try Directory.position(try Directory.field(in: record, at: 32) as UInt64),
                size: try Directory.position(try Directory.field(in: record, at: 40) as UInt64),
                offset: try Directory.position(try Directory.field(in: record, at: 48) as UInt64)
            )
        )
    }

    private mutating func open(_ end: ISO.`21320`.`1`.Archive.End) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        guard end.offset <= count, end.size <= count - end.offset else { throw .truncated }
        self.end = end
        step = .records
        try want(from: end.offset)
    }

    private mutating func want(from position: Int) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        guard entries.count < end.count else {
            wanted = nil
            return
        }
        let limit = end.offset + end.size
        guard position < limit else { throw .truncated }
        wanted = position..<position + min(Self.piece, limit - position)
    }

    private mutating func takeRecords(
        _ bytes: [Byte],
        to position: Int
    ) throws(ISO.`21320`.`1`.Archive.Directory.Error) {
        rest.append(contentsOf: bytes)
        var start = 0
        while entries.count < end.count, try Directory.recordLength(in: rest, at: start) != nil {
            entries.append(try Directory.entry(in: rest, at: &start))
        }
        rest.removeFirst(start)
        try want(from: position)
    }
}
