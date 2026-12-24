#if FileSystem
    import Byte
    import File_System
    import ISO_21320
    import Stream

    extension ISO.`21320`.`1`.Archive.Packing {

        struct Output: ~Copyable {
            let context: File.System.Write.Streaming.Context
        }
    }

    extension ISO.`21320`.`1`.Archive.Packing.Output: Stream.Writer {

        mutating func write(_ bytes: Span<Byte>) async throws(File.System.Write.Streaming.Error) {
            try File.System.Write.Streaming.write(chunk: bytes, to: context)
        }

        consuming func finish(_ bytes: Span<Byte>, _ end: Void) async throws(File.System.Write.Streaming.Error) {
            do throws(File.System.Write.Streaming.Error) {
                try File.System.Write.Streaming.write(chunk: bytes, to: context)
                try File.System.Write.Streaming.commit(context)
            } catch {
                File.System.Write.Streaming.cleanup(context)
                throw error
            }
        }

        consuming func close() async {
            File.System.Write.Streaming.cleanup(context)
        }
    }
#endif
