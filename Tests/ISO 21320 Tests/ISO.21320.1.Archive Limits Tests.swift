import Byte
import Testing

@testable import ISO_21320

enum `ISO.21320.1.Archive Limits Tests` {}

extension `ISO.21320.1.Archive Limits Tests` {
    @Suite
    struct `Archive limits` {
        @Test
        func `a path over 65,535 bytes is refused when it is added`() {
            var archive = ISO.`21320`.`1`.Archive()
            #expect(throws: ISO.`21320`.`1`.Archive.Error.path(length: 65_536)) {
                try archive.add(path: ISO.`21320`.`1`.Name(String(repeating: "a", count: 65_536)), data: [], compression: .disabled)
            }
        }

        @Test
        func `a path of exactly 65,535 bytes is written`() throws {
            var archive = ISO.`21320`.`1`.Archive()
            try archive.add(path: ISO.`21320`.`1`.Name(String(repeating: "a", count: 65_535)), data: [], compression: .disabled)
            #expect(archive.finalize().count > 65_535)
        }

        @Test
        func `a comment over 65,535 bytes or holding the end signature is refused`() {
            var archive = ISO.`21320`.`1`.Archive()
            #expect(throws: ISO.`21320`.`1`.Archive.Error.comment(length: 65_536)) {
                try archive.annotate(Array(repeating: Byte(bitPattern: 0), count: 65_536))
            }
            #expect(throws: ISO.`21320`.`1`.Archive.Error.signature) {
                try archive.annotate([0x50, 0x4B, 0x05, 0x06].map { Byte(bitPattern: $0) })
            }
        }
    }
}
