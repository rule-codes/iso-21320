import Byte
import Testing

@testable import ISO_21320

enum `ISO_21320_ Tests` {}

extension `ISO_21320_ Tests` {
    @Suite
    struct `ISO 21320 Tests` {
        @Suite struct Unit {}
        @Suite struct `Edge Case` {}
        @Suite struct Integration {}

        @Test
        func `CRC-32 checksum`() {

            let data: [Byte] = "123456789".utf8.map(Byte.init(bitPattern:))
            let crc = ISO.`21320`.CRC.`32`.checksum(data)
            #expect(crc == 0xCBF4_3926)
        }

        @Test
        func `Empty archive`() {
            let archive = ISO.`21320`.Archive()
            let bytes = archive.finalize()

            #expect(bytes.count >= 22)

            #expect(bytes[0] == 0x50)
            #expect(bytes[1] == 0x4B)
        }

        @Test
        func `Archive with stored file`() throws {
            var archive = ISO.`21320`.Archive()
            try archive.add(path: "test.txt", content: "Hello", compression: .disabled)
            let bytes = archive.finalize()

            #expect(bytes.count > 22)

            #expect(bytes[0] == 0x50)
            #expect(bytes[1] == 0x4B)
            #expect(bytes[2] == 0x03)
            #expect(bytes[3] == 0x04)
        }

        @Test
        func `Archive with compressed file`() throws {
            var archive = ISO.`21320`.Archive()

            let content = String(repeating: "Hello World! ", count: 100)
            try archive.add(path: "test.txt", content: content, compression: .enabled)
            let bytes = archive.finalize()

            #expect(bytes.count < content.utf8.count)
        }

        @Test
        func `A name prints as its path`() {
            let name: ISO.`21320`.Name = "word/document.xml"
            #expect("\(name)" == "word/document.xml")
        }

        @Test
        func `EPUB mimetype first`() throws {
            var archive = ISO.`21320`.Archive()
            try archive.add(path: "mimetype", content: "application/epub+zip", compression: .disabled)
            try archive.add(path: "META-INF/container.xml", content: "<xml/>", compression: .enabled)
            let bytes = archive.finalize()

            #expect(bytes[8] == 0x00)
            #expect(bytes[9] == 0x00)
        }
    }
}
