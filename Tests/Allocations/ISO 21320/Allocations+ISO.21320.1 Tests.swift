#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import ISO_21320
    import Testing

    extension Allocations {
        // CEILING: The archive keeps the entry, and IETF RFC 1951 compresses the data in its own buffers before
        //   the entry is stored when compression does not make it smaller.
        @Test
        func `ISO.21320.1.Archive.add(path:data:compression:metadata:) stores the entry`() {
            let data: [UInt8] = [1, 2, 3]
            Self.record("ISO.`21320`.`1`.Archive.add(path:data:compression:metadata:)", expected: 14) {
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
        func `ISO.21320.1.Archive.add(path:content:compression:metadata:) stores the entry`() {
            Self.record("ISO.`21320`.`1`.Archive.add(path:content:compression:metadata:)", expected: 15) {
                var archive = ISO.`21320`.`1`.Archive()
                do throws(ISO.`21320`.`1`.Archive.Error) {
                    try archive.add(path: "a", content: "abc")
                } catch {}
                Benchmark.consume(archive)
            }
        }

        // CEILING: The archive's bytes are one array that grows as the records are written. Reserving it
        //   in one piece would need the size of every record counted a second time by hand.
        @Test
        func `ISO.21320.1.Archive.finalize() writes an empty archive`() {
            Self.record("ISO.`21320`.`1`.Archive.finalize()", expected: 2) {
                let archive = ISO.`21320`.`1`.Archive()
                Benchmark.consume(archive.finalize())
            }
        }

        static let empty: [UInt8] = ISO.`21320`.`1`.Archive().finalize()

        // CEILING: The source reads the end record into arrays of its own and keeps the closure that reads.
        @Test(.timeLimit(.minutes(1)))
        func `ISO.21320.1.Archive.Source.init(count:read:) opens an empty archive`() async {
            precondition(Self.empty.count == 22)
            await Self.record("ISO.`21320`.`1`.Archive.Source.init(count:read:)", expected: 4) {
                do throws(ISO.`21320`.`1`.Archive.Failure<Never, Never>) {
                    let source = try await ISO.`21320`.`1`.Archive.Source<Never>(count: 22) { position, output in
                        for byte in Self.empty[position...] where !output.isFull {
                            output.append(Byte(bitPattern: byte))
                        }
                    }
                    Benchmark.consume(source)
                } catch {
                    Benchmark.consume(error)
                }
            }
        }
    }
#endif
