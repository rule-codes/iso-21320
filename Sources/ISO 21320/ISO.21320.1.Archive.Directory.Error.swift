public import Byte
public import IETF_RFC_1951

extension ISO.`21320`.`1`.Archive.Directory {

    @frozen public enum Error: Swift::Error, Equatable {

        case unterminated

        case truncated

        case signature(expected: UInt32, found: UInt32)

        case zip64

        case disks

        case name([Byte])

        case extra(path: ISO.`21320`.`1`.Name)

        case contradiction(path: ISO.`21320`.`1`.Name, header: ISO.`21320`.`1`.Archive.Directory.Header)

        case encrypted(path: ISO.`21320`.`1`.Name)

        case compression(path: ISO.`21320`.`1`.Name, method: UInt16)

        case deflate(IETF.RFC.`1951`.Error)

        case size(expected: Int, found: Int)

        case limit(path: ISO.`21320`.`1`.Name, size: Int)

        case checksum(expected: UInt32, found: UInt32)
    }
}

extension ISO.`21320`.`1`.Archive.Directory.Error: Swift.Hashable {}
