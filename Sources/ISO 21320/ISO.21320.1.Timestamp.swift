public import Calendar_Gregorian
import Time

extension ISO.`21320`.`1` {

    @frozen public struct Timestamp: Hashable {

        public let moment: Calendar.Moment<Calendar.Gregorian.Date>

        public init(
            _ moment: Calendar.Moment<Calendar.Gregorian.Date>
        ) throws(ISO.`21320`.`1`.Timestamp.Error) {
            let year = Int(moment.date.year)
            guard Self.years.contains(year) else { throw .year(year) }
            let fraction = (moment.millisecond.value, moment.microsecond.value, moment.nanosecond.value)
            guard moment.second.value.isMultiple(of: 2), fraction == (0, 0, 0) else { throw .precision }
            self.moment = moment
        }
    }
}

extension ISO.`21320`.`1`.Timestamp {

    static let years = 1980...2107

    // SOURCE: PKWARE APPNOTE 4.4.6, MS-DOS date and time: two-second steps from 1980, no zone.
    public init(date: UInt16, time: UInt16) throws(ISO.`21320`.`1`.Timestamp.Error) {
        let moment: Calendar.Moment<Calendar.Gregorian.Date>
        do throws(Calendar.Gregorian.Moment.Error) {
            moment = try Calendar.Moment<Calendar.Gregorian.Date>(
                year: 1980 + Int(date >> 9),
                month: Int(date >> 5 & 0x0F),
                day: Int(date & 0x1F),
                hour: Int(time >> 11),
                minute: Int(time >> 5 & 0x3F),
                second: Int(time & 0x1F) * 2
            )
        } catch {
            throw .impossible(date: date, time: time)
        }
        try self.init(moment)
    }

    public var date: UInt16 {
        let year = Int(moment.date.year) - Self.years.lowerBound
        return UInt16(year << 9 | Int(moment.date.month) << 5 | Int(moment.date.day))
    }

    public var time: UInt16 {
        UInt16(moment.hour.value << 11 | moment.minute.value << 5 | moment.second.value / 2)
    }
}
