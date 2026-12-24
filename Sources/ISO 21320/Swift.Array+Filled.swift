import Byte
import _Concurrency

extension Array where Element == Byte {

    package static func filled<Value, Failure: Swift::Error>(
        capacity: Int,
        _ body: (inout OutputSpan<Byte>) async throws(Failure) -> Value
    ) async throws(Failure) -> (bytes: [Byte], value: Value) {
        let scratch = UnsafeMutableBufferPointer<Byte>.allocate(capacity: capacity)
        defer { unsafe scratch.deallocate() }
        var output = unsafe OutputSpan(buffer: scratch, initializedCount: 0)
        let value: Value
        do throws(Failure) { value = try await body(&output) } catch {
            _ = unsafe output.finalize(for: scratch)
            throw error
        }
        let count = unsafe output.finalize(for: scratch)
        return (unsafe Array(UnsafeBufferPointer(rebasing: scratch[..<count])), value)
    }
}
