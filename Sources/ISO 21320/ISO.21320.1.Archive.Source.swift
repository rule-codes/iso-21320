public import Byte
public import Cardinal
internal import _Concurrency

extension ISO.`21320`.`1`.Archive {

    public struct Source<Fault: Swift::Error>: Sendable {

        public let entries: [ISO.`21320`.`1`.Archive.Directory.Entry]

        public let comment: [Byte]

        let count: Int

        let fill: @Sendable (Int, inout OutputSpan<Byte>) async throws(Fault) -> Void

        public init(
            count: Cardinal,
            read: @escaping @Sendable (_ position: Int, _ output: inout OutputSpan<Byte>) async throws(Fault) -> Void
        ) async throws(ISO.`21320`.`1`.Archive.Failure<Fault, Never>) {
            var listing = ISO.`21320`.`1`.Archive.Directory.Listing(count: Int(clamping: count))
            while let range = listing.wanted {
                let bytes = try await Self.bytes(in: range, read)
                do throws(ISO.`21320`.`1`.Archive.Directory.Error) { try listing.take(bytes) } catch { throw .directory(error) }
            }
            self.entries = listing.entries
            self.comment = listing.comment
            self.count = Int(clamping: count)
            self.fill = read
        }
    }
}

extension ISO.`21320`.`1`.Archive.Source {

    public func read(
        _ entry: ISO.`21320`.`1`.Archive.Directory.Entry,
        limit: Cardinal = .max
    ) async throws(ISO.`21320`.`1`.Archive.Failure<Fault, Never>) -> Reader {
        guard Cardinal(UInt(entry.size)) <= limit else { throw .directory(.limit(path: entry.path, size: entry.size)) }
        return Reader(self, ISO.`21320`.`1`.Archive.Directory.Contents(entry, in: try await local(entry).data))
    }

    func local(
        _ entry: ISO.`21320`.`1`.Archive.Directory.Entry
    ) async throws(ISO.`21320`.`1`.Archive.Failure<Fault, Never>) -> (fields: [ISO.`21320`.`1`.Field], data: Range<Int>) {
        typealias Directory = ISO.`21320`.`1`.Archive.Directory
        let start = entry.record.offset
        let fixed = try await bytes(at: start, count: Directory.length.local)
        let length: Int
        do throws(Directory.Error) { length = try Directory.headerLength(in: fixed) } catch { throw .directory(error) }
        let header = try await bytes(at: start, count: length)
        do throws(Directory.Error) {
            return (try entry.check(header), try entry.data(after: length, in: count))
        } catch {
            throw .directory(error)
        }
    }

    func bytes(at start: Int, count: Int) async throws(ISO.`21320`.`1`.Archive.Failure<Fault, Never>) -> [Byte] {
        guard start <= self.count, count <= self.count - start else { throw .directory(.truncated) }
        return try await Self.bytes(in: start..<start + count, fill)
    }

    static func bytes(
        in range: Range<Int>,
        _ fill: (Int, inout OutputSpan<Byte>) async throws(Fault) -> Void
    ) async throws(ISO.`21320`.`1`.Archive.Failure<Fault, Never>) -> [Byte] {
        let bytes: [Byte]
        do throws(Fault) {
            bytes = try await [Byte].filled(capacity: range.count) { output throws(Fault) in
                var before = -1
                while !output.isFull, output.count > before {
                    before = output.count
                    try await fill(range.lowerBound + before, &output)
                }
            }.bytes
        } catch {
            throw .source(error)
        }
        guard bytes.count == range.count else { throw .directory(.truncated) }
        return bytes
    }
}
