import ISO_21320
import Testing

enum `ISO.21320.Paths Tests` {}

extension `ISO.21320.Paths Tests` {
    @Suite
    struct Unit {
        @Test
        func `The path without the part names the same type`() {
            #expect(ISO.`21320`.Archive.self == ISO.`21320`.`1`.Archive.self)
            #expect(ISO.`21320`.Name.self == ISO.`21320`.`1`.Name.self)
            #expect(ISO.`21320`.Compression.Setting.self == ISO.`21320`.`1`.Compression.Setting.self)
            #expect(ISO.`21320`.Archive.Directory.Entry.self == ISO.`21320`.`1`.Archive.Directory.Entry.self)
        }
    }
}
