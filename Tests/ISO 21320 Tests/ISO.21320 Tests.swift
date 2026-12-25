import ISO_21320
import Testing

@Suite
struct `ISO.21320 Tests` {
    @Test
    func `the family's namespace is named by its number`() {
        #expect("\(ISO.`21320`.self)" == "`21320`")
    }
}
