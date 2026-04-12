//
//  Models.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import Foundation

struct Category: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    
    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

struct Expense: Identifiable, Codable {
    let id: UUID
    var amount: Decimal
    var categoryId: UUID
    var month: Int
    var year: Int
    var note: String
    var dateCreated: Date
    
    init(id: UUID = UUID(), amount: Decimal, categoryId: UUID, month: Int, year: Int, note: String = "", dateCreated: Date = Date()) {
        self.id = id
        self.amount = amount
        self.categoryId = categoryId
        self.month = month
        self.year = year
        self.note = note
        self.dateCreated = dateCreated
    }
}

extension Expense {
    var monthYear: String {
        let monthName = Calendar.current.monthSymbols[month - 1]
        return "\(monthName) \(year)"
    }
}

struct AccountSnapshot: Identifiable, Codable, Hashable {
    let id: UUID
    var date: Date
    var amount: Decimal

    init(id: UUID = UUID(), date: Date, amount: Decimal) {
        self.id = id
        self.date = date
        self.amount = amount
    }
}

struct StatementSchedule: Codable, Hashable {
    enum Frequency: Int, Codable, CaseIterable, Hashable {
        case monthly = 1
        case quarterly = 3
        case semiAnnually = 6
        case annually = 12

        var label: String {
            switch self {
            case .monthly: return "Monthly"
            case .quarterly: return "Quarterly"
            case .semiAnnually: return "Semi-Annually"
            case .annually: return "Annually"
            }
        }
    }

    var frequency: Frequency
    var useLastDay: Bool
    var specificDay: Int
    var startMonth: Int

    var dueMonths: [Int] {
        Array(stride(from: startMonth, through: 12, by: frequency.rawValue))
    }

    func mostRecentDueDate(asOf date: Date = Date()) -> Date? {
        let cal = Calendar.current
        let today = cal.startOfDay(for: date)
        let dueSet = Set(dueMonths)

        var year = cal.component(.year, from: date)
        var month = cal.component(.month, from: date)

        for _ in 0..<13 {
            if dueSet.contains(month),
               let dueDate = dueDateIn(year: year, month: month),
               cal.startOfDay(for: dueDate) <= today {
                return dueDate
            }
            month -= 1
            if month < 1 {
                month = 12
                year -= 1
            }
        }
        return nil
    }

    private func dueDateIn(year: Int, month: Int) -> Date? {
        let cal = Calendar.current
        guard let monthDate = cal.date(from: DateComponents(year: year, month: month)),
              let range = cal.range(of: .day, in: .month, for: monthDate) else { return nil }
        let day = useLastDay ? range.count : min(specificDay, range.count)
        return cal.date(from: DateComponents(year: year, month: month, day: day))
    }

    static func cycleLabel(frequency: Frequency, startMonth: Int) -> String {
        let symbols = Calendar.current.shortMonthSymbols
        let months = stride(from: startMonth, through: 12, by: frequency.rawValue)
        return months.map { symbols[$0 - 1] }.joined(separator: ", ")
    }
}

struct TrackingInstitution: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var sortOrder: Int
    var addedMonth: Int
    var addedYear: Int
    var removedMonth: Int?
    var removedYear: Int?

    init(id: UUID = UUID(), name: String, sortOrder: Int = 0, addedMonth: Int, addedYear: Int) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.addedMonth = addedMonth
        self.addedYear = addedYear
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        sortOrder = try container.decode(Int.self, forKey: .sortOrder)
        addedMonth = try container.decodeIfPresent(Int.self, forKey: .addedMonth) ?? 1
        addedYear = try container.decodeIfPresent(Int.self, forKey: .addedYear) ?? Calendar.current.component(.year, from: Date())
        removedMonth = try container.decodeIfPresent(Int.self, forKey: .removedMonth)
        removedYear = try container.decodeIfPresent(Int.self, forKey: .removedYear)
    }

    func isActive(month: Int, year: Int) -> Bool {
        let addedAt = addedYear * 12 + addedMonth
        let current = year * 12 + month
        guard current >= addedAt else { return false }
        if let ry = removedYear, let rm = removedMonth {
            let removedAt = ry * 12 + rm
            return current < removedAt
        }
        return true
    }
}

struct MonthCompletionRecord: Codable {
    var completedInstitutionIds: Set<UUID>
    
    init(completedInstitutionIds: Set<UUID> = []) {
        self.completedInstitutionIds = completedInstitutionIds
    }
}

struct InvestmentAccount: Identifiable, Codable {
    let id: UUID
    var name: String
    var startDate: Date
    var startingAmount: Decimal
    var snapshots: [AccountSnapshot]
    var isRetirement: Bool
    var statementSchedule: StatementSchedule?

    init(id: UUID = UUID(), name: String, startDate: Date, startingAmount: Decimal, snapshots: [AccountSnapshot] = [], isRetirement: Bool = false, statementSchedule: StatementSchedule? = nil) {
        self.id = id
        self.name = name
        self.startDate = startDate
        self.startingAmount = startingAmount
        self.snapshots = snapshots
        self.isRetirement = isRetirement
        self.statementSchedule = statementSchedule
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        startDate = try container.decode(Date.self, forKey: .startDate)
        startingAmount = try container.decode(Decimal.self, forKey: .startingAmount)
        snapshots = try container.decode([AccountSnapshot].self, forKey: .snapshots)
        isRetirement = try container.decodeIfPresent(Bool.self, forKey: .isRetirement) ?? false
        statementSchedule = try container.decodeIfPresent(StatementSchedule.self, forKey: .statementSchedule)
    }

    var isStatementCurrent: Bool? {
        guard let schedule = statementSchedule,
              let dueDate = schedule.mostRecentDueDate() else { return nil }
        let cal = Calendar.current
        return snapshots.contains { cal.startOfDay(for: $0.date) >= cal.startOfDay(for: dueDate) }
    }

    var allDataPoints: [AccountSnapshot] {
        var points = [AccountSnapshot(date: startDate, amount: startingAmount)]
        points.append(contentsOf: snapshots)
        return points.sorted { $0.date < $1.date }
    }

    func interpolatedValue(at date: Date) -> Decimal {
        let points = allDataPoints
        guard let first = points.first, let last = points.last else { return 0 }

        let target = Calendar.current.startOfDay(for: date)

        if target < Calendar.current.startOfDay(for: first.date) { return 0 }
        if target == Calendar.current.startOfDay(for: first.date) { return first.amount }
        if target >= Calendar.current.startOfDay(for: last.date) { return last.amount }

        for i in 0..<(points.count - 1) {
            let aDate = Calendar.current.startOfDay(for: points[i].date)
            let bDate = Calendar.current.startOfDay(for: points[i + 1].date)

            if target >= aDate && target <= bDate {
                if aDate == bDate { return points[i + 1].amount }
                let totalInterval = Decimal(bDate.timeIntervalSince(aDate))
                let elapsed = Decimal(target.timeIntervalSince(aDate))
                let fraction = elapsed / totalInterval
                return points[i].amount + fraction * (points[i + 1].amount - points[i].amount)
            }
        }

        return last.amount
    }
}
