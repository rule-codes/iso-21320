import Stream
import Synchronization
import _Concurrency

final class Trace: Sendable {
    struct State {
        var bytes: [Byte] = []
        var reads: [Range<Int>] = []
    }

    // SAFETY: The test and the stream it handed over share this state, and a stream may write from any task.
    let state = Mutex(State())

    var bytes: [Byte] { state.withLock { $0.bytes } }

    var reads: [Range<Int>] { state.withLock { $0.reads } }

    func forget() { state.withLock { $0 = State() } }
}

enum Fault: Swift.Error, Equatable { case refused }

struct Pieces: Stream.Reader {
    var rest: ArraySlice<Byte>
    let piece: Int
    var isCut = false

    mutating func read(into output: inout OutputSpan<Byte>) async throws(Fault) -> Void? {
        guard !rest.isEmpty else {
            if isCut { throw .refused }
            return ()
        }
        for _ in 0..<min(piece, output.freeCapacity) {
            guard let byte = rest.popFirst() else { return nil }
            output.append(byte)
        }
        return nil
    }

    consuming func close() async {}
}

struct Appended: Stream.Writer {
    let trace: Trace
    var allowed = Int.max

    mutating func write(_ piece: Span<Byte>) async throws(Fault) {
        guard allowed > 0 else { throw .refused }
        allowed -= 1
        trace.state.withLock { state in for index in piece.indices { state.bytes.append(piece[index]) } }
    }

    consuming func finish(_ piece: Span<Byte>, _ end: Void) async throws(Fault) { try await write(piece) }

    consuming func close() async {}
}
