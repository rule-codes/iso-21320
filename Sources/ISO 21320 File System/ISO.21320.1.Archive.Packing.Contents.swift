#if FileSystem
    import Byte
    import Cardinal
    import File_System
    import ISO_21320
    import Stream

    extension ISO.`21320`.`1`.Archive.Packing {

        struct Contents: ~Copyable {
            var handle: File.Handle

            init(_ handle: consuming File.Handle) {
                self.handle = handle
            }
        }
    }

    extension ISO.`21320`.`1`.Archive.Packing.Contents: Stream.Reader {

        mutating func read(into output: inout OutputSpan<Byte>) async throws(Kernel.IO.Read.Error) -> Void? {
            let bytes = try handle.read(count: Cardinal(UInt(output.freeCapacity)))
            for byte in bytes { output.append(byte) }
            return bytes.isEmpty ? () : nil
        }

        consuming func close() async {}
    }
#endif
