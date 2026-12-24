public import Byte
public import Stream
internal import _Concurrency

extension ISO.`21320`.`1`.Archive.Source {

    public struct Reader: Sendable {

        let source: ISO.`21320`.`1`.Archive.Source<Fault>

        var contents: ISO.`21320`.`1`.Archive.Directory.Contents

        var ready: [Byte] = []

        var given = 0

        var failed: ISO.`21320`.`1`.Archive.Directory.Error?

        init(_ source: ISO.`21320`.`1`.Archive.Source<Fault>, _ contents: ISO.`21320`.`1`.Archive.Directory.Contents) {
            self.source = source
            self.contents = contents
        }
    }
}

extension ISO.`21320`.`1`.Archive.Source.Reader: Stream.Reader {

    public typealias Failure = ISO.`21320`.`1`.Archive.Failure<Fault, Never>

    public mutating func read(into output: inout OutputSpan<Byte>) async throws(Failure) -> Void? {
        while given == ready.count {
            if let failed { throw .directory(failed) }
            guard let range = contents.wanted else {
                do throws(ISO.`21320`.`1`.Archive.Directory.Error) { try contents.finish() } catch { throw .directory(error) }
                return ()
            }
            let bytes = try await source.bytes(at: range.lowerBound, count: range.count)
            ready.removeAll(keepingCapacity: true)
            given = 0
            do throws(ISO.`21320`.`1`.Archive.Directory.Error) { try contents.take(bytes, into: &ready) } catch {
                ready = []
                failed = error
                throw .directory(error)
            }
        }
        let count = min(output.freeCapacity, ready.count - given)
        for index in given..<given + count { output.append(ready[index]) }
        given += count
        return nil
    }

    public consuming func close() async {}
}
