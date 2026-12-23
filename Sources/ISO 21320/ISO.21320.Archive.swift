public import Byte
import IETF_RFC_1951

extension ISO.`21320` {

    @frozen public struct Archive {

        private var entries: [Entry]

        private var comment: [Byte]

        public init() {
            self.entries = []
            self.comment = []
        }
    }
}

extension ISO.`21320`.Archive {

    public mutating func add(
        path: ISO.`21320`.Name,
        data: [UInt8],
        compression: ISO.`21320`.Compression.Setting = .enabled,
        metadata: ISO.`21320`.Metadata? = nil
    ) throws(ISO.`21320`.Archive.Error) {
        let length = path.length
        guard length <= Int(UInt16.max) else { throw .path(length: length) }
        let metadata: ISO.`21320`.Metadata =
            if let metadata { metadata } else { try Self.metadata(for: path) }
        let remark = metadata.comment.utf8.count
        guard remark <= Int(UInt16.max) else { throw .comment(length: remark) }
        for field in metadata.fields
        where field.identifier == ISO.`21320`.Field.zip64 || field.identifier == ISO.`21320`.Field.timestamp {
            throw .field(identifier: field.identifier)
        }
        var modified: Int32?
        if let instant = metadata.modified {
            guard let seconds = Int32(exactly: instant.seconds) else { throw .modified(seconds: instant.seconds) }
            modified = seconds
        }
        let entry = Entry(path: path, data: data, compression: compression, metadata: metadata, modified: modified)
        let extra = entry.record.extraLength
        guard extra <= Int(UInt16.max) else { throw .fields(length: extra) }
        entries.append(entry)
    }

    public mutating func add(
        path: ISO.`21320`.Name,
        content: String,
        compression: ISO.`21320`.Compression.Setting = .enabled,
        metadata: ISO.`21320`.Metadata? = nil
    ) throws(ISO.`21320`.Archive.Error) {
        try add(path: path, data: Array(content.utf8), compression: compression, metadata: metadata)
    }

    public mutating func annotate(_ comment: [Byte]) throws(ISO.`21320`.Archive.Error) {
        guard comment.count <= Int(UInt16.max) else { throw .comment(length: comment.count) }
        let signature: [Byte] = [0x50, 0x4B, 0x05, 0x06].map { Byte(bitPattern: $0) }
        for start in comment.indices where comment[start...].starts(with: signature) { throw .signature }
        self.comment = comment
    }

    public consuming func finalize() -> [UInt8] {
        var output: [UInt8] = []
        var records: [ISO.`21320`.Archive.Record] = []
        records.reserveCapacity(entries.count)

        for entry in entries {
            var record = entry.record
            record.offset = output.count
            record.writeLocal(to: &output)
            output.append(contentsOf: entry.data)
            records.append(record)
        }

        let start = output.count
        for record in records { record.writeCentral(to: &output) }

        ISO.`21320`.Archive.End(count: records.count, size: output.count - start, offset: start)
            .write(comment: comment.map(\.underlying), to: &output)

        return output
    }

    private static func metadata(
        for path: ISO.`21320`.Name
    ) throws(ISO.`21320`.Archive.Error) -> ISO.`21320`.Metadata {
        let mode =
            path.namesDirectory
            ? ISO.`21320`.Mode(kind: .directory, permissions: 0o755)
            : ISO.`21320`.Mode(kind: .file, permissions: 0o644)
        do throws(ISO.`21320`.Timestamp.Error) {
            return ISO.`21320`.Metadata(
                timestamp: try ISO.`21320`.Timestamp(date: 0x0021, time: 0),
                mode: mode
            )
        } catch {
            throw .timestamp(error)
        }
    }
}
