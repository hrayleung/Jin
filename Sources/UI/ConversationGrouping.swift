import Foundation

enum ConversationGrouping {
    static func groupedConversations(
        _ conversations: [ConversationEntity],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [(key: String, value: [ConversationEntity])] {
        let starred = ConversationActivitySupport.sortedByActivityDescending(
            conversations.filter { $0.isStarred == true }
        )

        let unstarred = conversations.filter { $0.isStarred != true }
        let periods = Periods(now: now, calendar: calendar)
        let grouped = Dictionary(grouping: unstarred) { conversation in
            periods.name(for: ConversationActivitySupport.activityDate(for: conversation))
        }

        var result: [(key: String, value: [ConversationEntity])] = []
        if !starred.isEmpty {
            result.append((key: "Starred", value: starred))
        }

        for key in ["Today", "Yesterday", "Previous 7 Days", "Older"] {
            guard let values = grouped[key] else { continue }
            result.append((key: key, value: ConversationActivitySupport.sortedByActivityDescending(values)))
        }

        return result
    }

    static func relativeDateString(
        for date: Date,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> String {
        Periods(now: now, calendar: calendar).name(for: date)
    }

    /// Where the periods begin and end, worked out once for all chats instead of by asking the calendar about each.
    private struct Periods {
        private let today: Range<Date>?
        private let yesterday: Range<Date>?
        private let weekAgo: Date?

        init(now: Date, calendar: Calendar) {
            func day(containing date: Date?) -> Range<Date>? {
                date.flatMap { calendar.dateInterval(of: .day, for: $0) }.map { $0.start..<$0.end }
            }
            today = day(containing: now)
            yesterday = day(containing: calendar.date(byAdding: .day, value: -1, to: now))
            weekAgo = calendar.date(byAdding: .day, value: -7, to: now)
        }

        func name(for date: Date) -> String {
            if let today, today.contains(date) { return "Today" }
            if let yesterday, yesterday.contains(date) { return "Yesterday" }
            if let weekAgo, date > weekAgo { return "Previous 7 Days" }
            return "Older"
        }
    }
}
