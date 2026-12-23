import Foundation

/// Meetings under the day they were held on, the way people call it.
struct Day: Equatable, Identifiable {
    let date: Date
    let title: String
    let meetings: [Meeting]

    var id: Date { date }

    /// `meetings` have to be sorted, newest first.
    static func days(of meetings: [Meeting], now: Date, calendar: Calendar = .current) -> [Day] {
        meetings.chunked { calendar.startOfDay(for: $0.started) }.map { date, meetings in
            Day(date: date, title: title(of: date, now: now, calendar: calendar), meetings: meetings)
        }
    }

    private static func title(of date: Date, now: Date, calendar: Calendar) -> String {
        let days = calendar.dateComponents([.day], from: date, to: calendar.startOfDay(for: now)).day ?? 0
        let isThisYear = calendar.isDate(date, equalTo: now, toGranularity: .year)
        switch days {
        case 0: return "Today"
        case 1: return "Yesterday"
        case 2..<7: return date.formatted(.dateTime.weekday(.wide))
        default: return date.formatted(isThisYear ? .dateTime.weekday().month().day() : .dateTime.year().month().day())
        }
    }
}

private extension Array {
    func chunked<Key: Equatable>(by key: (Element) -> Key) -> [(Key, [Element])] {
        reduce(into: []) { chunks, element in
            let key = key(element)
            if chunks.last?.0 == key {
                chunks[chunks.count - 1].1.append(element)
            } else {
                chunks.append((key, [element]))
            }
        }
    }
}
