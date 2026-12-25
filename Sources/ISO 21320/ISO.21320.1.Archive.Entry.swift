import Byte
import CRC
import IETF_RFC_1951

extension ISO.`21320`.`1`.Archive {

    @usableFromInline struct Entry: Sendable {
        let record: ISO.`21320`.`1`.Archive.Record
        let fields: [ISO.`21320`.`1`.Field]
        let data: [UInt8]
    }
}

extension ISO.`21320`.`1`.Archive.Entry {

    init(
        path: ISO.`21320`.`1`.Name,
        data: [UInt8],
        compression: ISO.`21320`.`1`.Compression.Setting,
        metadata: ISO.`21320`.`1`.Metadata?
    ) throws(ISO.`21320`.`1`.Archive.Error) {
        var record = try ISO.`21320`.`1`.Archive.Record(path: path, metadata: metadata)
        var stored = data
        if compression == .enabled && !data.isEmpty {
            let deflated = IETF.RFC.`1951`.compress(data.lazy.map(Byte.init(bitPattern:)), level: .balanced)
            if deflated.count < data.count {
                stored = deflated.map(\.underlying)
                record.method = ISO.`21320`.`1`.Compression.Method.deflate.rawValue
            }
        }
        // SOURCE: PKWARE APPNOTE 4.4.7, the CRC-32 of the uncompressed data.
        record.checksum = CRC<UInt32>.checksum(data, .v42)
        record.compressed = stored.count
        record.size = data.count
        self.init(record: record, fields: record.stated, data: stored)
    }
}
