#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import ISO_21320
    import Testing

    extension Allocations {
        // CEILING: The archive keeps the entry, and IETF RFC 1951 compresses the data in its own buffers before
        //   the entry is stored when compression does not make it smaller.
        @Test
        func `ISO.21320.1.Archive.add(path:data:compression:) stores the entry`() {
            let data: [UInt8] = [1, 2, 3]
            Self.record("ISO.`21320`.`1`.Archive.add(path:data:compression:)", expected: 10) {
                var archive = ISO.`21320`.`1`.Archive()
                do throws(ISO.`21320`.`1`.Archive.Error) {
                    try archive.add(path: "a", data: data)
                } catch {}
                Benchmark.consume(archive)
            }
        }

        // CEILING: The archive keeps the entry and its bytes, and IETF RFC 1951 compresses them in its own
        //   buffers before the entry is stored when compression does not make it smaller.
        @Test
        func `ISO.21320.1.Archive.add(path:content:compression:) stores the entry`() {
            Self.record("ISO.`21320`.`1`.Archive.add(path:content:compression:)", expected: 11) {
                var archive = ISO.`21320`.`1`.Archive()
                do throws(ISO.`21320`.`1`.Archive.Error) {
                    try archive.add(path: "a", content: "abc")
                } catch {}
                Benchmark.consume(archive)
            }
        }
    }
#endif
