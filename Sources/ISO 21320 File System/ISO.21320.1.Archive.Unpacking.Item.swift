#if FileSystem
    import Calendar_Gregorian
    import File_System
    import ISO_21320
    import Time

    extension ISO.`21320`.`1`.Archive.Unpacking {

        struct Item {
            let entry: ISO.`21320`.`1`.Archive.Directory.Entry
            let components: [Swift.String]
            let kind: ISO.`21320`.`1`.Mode.Kind
            var target = ""
        }
    }

    extension ISO.`21320`.`1`.Archive.Unpacking.Item {

        init<Fault: Swift.Error>(
            _ entry: ISO.`21320`.`1`.Archive.Directory.Entry,
            refusing _: Fault.Type
        ) throws(ISO.`21320`.`1`.Archive.Unpacking.Error<Fault>) {
            let name = entry.path.rawValue
            let units = name.utf8
            guard !units.isEmpty, units.first != UInt8(ascii: "/"),
                !units.contains(UInt8(ascii: "\\")), !units.contains(0)
            else { throw .name(entry.path) }
            var components: [Swift.String] = []
            for part in units.split(separator: UInt8(ascii: "/")) {
                let component = Swift.String(decoding: part, as: UTF8.self)
                if component == "." { continue }
                guard component != "..", !Self.isDrive(component) else { throw .name(entry.path) }
                components.append(component)
            }
            guard !components.isEmpty else { throw .name(entry.path) }
            var kind = entry.kind
            if units.last == UInt8(ascii: "/") {
                guard kind == .directory || entry.size == 0 else { throw .kind(entry.path) }
                kind = .directory
            }
            if case .other = kind { throw .kind(entry.path) }
            self.init(entry: entry, components: components, kind: kind)
        }

        static func isDrive(_ component: Swift.String) -> Bool {
            let units = Array(component.utf8.prefix(2))
            guard units.count == 2, units[1] == UInt8(ascii: ":") else { return false }
            return (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(units[0] | 0x20)
        }

        var modified: Time.Instant? {
            if let modified = entry.modified { return modified }
            do throws(ISO.`21320`.`1`.Timestamp.Error) {
                let moment = try entry.timestamp.moment
                return Time.Instant(
                    secondsSinceUnixEpoch: Int64(clamping: Calendar.Gregorian.Conversion.seconds(from: moment))
                )
            } catch {
                return nil
            }
        }

        var permissions: File.System.Metadata.Permissions? {
            entry.mode.map { File.System.Metadata.Permissions(rawValue: $0.permissions & 0o777) }
        }
    }
#endif
