import Byte
import CRC
import IETF_RFC_1951
import Time

extension ISO.`21320`.Archive {

    @usableFromInline struct Entry: Sendable {
        var record: ISO.`21320`.Archive.Record
        let data: [UInt8]
    }
}

extension ISO.`21320`.Archive.Entry {

    init(
        path: ISO.`21320`.Name,
        data: [UInt8],
        compression: ISO.`21320`.Compression.Setting,
        metadata: ISO.`21320`.Metadata,
        modified: Int32?
    ) {
        var stored = data
        var method = ISO.`21320`.Compression.Method.stored
        if compression == .enabled && !data.isEmpty {
            let deflated = IETF.RFC.`1951`.compress(data.lazy.map(Byte.init(bitPattern:)), level: .balanced)
            if deflated.count < data.count {
                stored = deflated.map(\.underlying)
                method = .deflate
            }
        }
        let isDirectory = path.namesDirectory
        let attributes: UInt32 = (isDirectory ? 0x10 : 0) | UInt32(metadata.mode?.rawValue ?? 0) << 16
        let isASCII = path.isASCII && metadata.comment.utf8.allSatisfy { $0 < 0x80 }
        self.init(
            record: ISO.`21320`.Archive.Record(
                made: metadata.mode == nil ? 0x001E : 0x031E,
                flags: isASCII ? 0 : 0x0800,
                method: method.rawValue,
                time: metadata.timestamp.time,
                date: metadata.timestamp.date,
                checksum: CRC<UInt32>.checksum(data, .v42),
                compressed: stored.count,
                size: data.count,
                offset: 0,
                attributes: attributes,
                name: path.utf8.map(Byte.init(bitPattern:)),
                comment: metadata.comment.utf8.map(Byte.init(bitPattern:)),
                modified: modified,
                fields: metadata.fields
            ),
            data: stored
        )
    }
}
