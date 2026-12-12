public import Byte
import Standard_Library_Extensions

extension ISO.`21320`.CRC {

    @frozen public enum `32` {}
}

extension ISO.`21320`.CRC.`32` {

    @usableFromInline
    static let table: [UInt32] = {
        var table = [UInt32](repeating: 0, count: 256)
        for i in table.indices {
            var crc = UInt32(i)
            for _ in 0..<8 {
                if crc & 1 != 0 {
                    crc = (crc >> 1) ^ 0xEDB8_8320
                } else {
                    crc >>= 1
                }
            }
            table[i] = crc
        }
        return table
    }()

    @inlinable
    public static func checksum<Bytes>(_ data: Bytes) -> UInt32
    where Bytes: Swift::Sequence, Bytes.Element == Byte {

        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            let index = Int((crc ^ UInt32(byte.underlying)) & 0xFF)
            crc = (crc >> 8) ^ table[index]
        }
        return crc ^ 0xFFFF_FFFF
    }

}
