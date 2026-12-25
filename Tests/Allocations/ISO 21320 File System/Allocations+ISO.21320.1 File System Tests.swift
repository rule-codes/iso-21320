#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import File_System
    import ISO_21320
    import ISO_21320_File_System
    import Testing

    extension Allocations {
        // CEILING: Reading the size of a missing file copies the path for the system call and builds the error.
        @Test(.timeLimit(.minutes(1)))
        func `ISO.21320.1.Archive.Source.init(contentsOf:) refuses a missing file`() async {
            await Self.record("ISO.`21320`.`1`.Archive.Source.init(contentsOf:)", expected: 2) {
                do throws(ISO.`21320`.`1`.Archive.Failure<ISO.`21320`.`1`.Archive.Disk.Error, Never>) {
                    let source = try await ISO.`21320`.`1`.Archive.Source<ISO.`21320`.`1`.Archive.Disk.Error>(
                        contentsOf: "/nonexistent.zip"
                    )
                    Benchmark.consume(source)
                } catch {
                    Benchmark.consume(error)
                }
            }
        }
    }
#endif
