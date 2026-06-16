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

// MARK: - Simulation

struct StockOptionGrant: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var quantity: Int
    var strikePrice: Double
    var fmv: Double
    var saleYear: Int
    var taxRate: Double
    var vestingStartYear: Int
    var vestingYears: Int

    init(id: UUID = UUID(), name: String = "", quantity: Int = 0, strikePrice: Double = 0, fmv: Double = 0, saleYear: Int = 2030, taxRate: Double = 30, vestingStartYear: Int = 2027, vestingYears: Int = 0) {
        self.id = id
        self.name = name
        self.quantity = quantity
        self.strikePrice = strikePrice
        self.fmv = fmv
        self.saleYear = saleYear
        self.taxRate = taxRate
        self.vestingStartYear = vestingStartYear
        self.vestingYears = vestingYears
    }

    func vestedFraction(atYear year: Int) -> Double {
        guard vestingYears > 0 else { return 1.0 }
        let yearsVested = year - vestingStartYear + 1
        guard yearsVested > 0 else { return 0.0 }
        return min(1.0, Double(yearsVested) / Double(vestingYears))
    }

    func proceeds(atYear year: Int) -> Double {
        guard year == saleYear else { return 0 }
        let fraction = vestedFraction(atYear: year)
        guard fraction > 0, fmv > strikePrice else { return 0 }
        let vestedQty = Double(quantity) * fraction
        let grossProceeds = vestedQty * (fmv - strikePrice)
        return grossProceeds * (1.0 - taxRate / 100.0)
    }
}

// MARK: - Tax Estimation

enum TaxEstimator {
    struct TaxBracketData {
        let deduction: Decimal
        let brackets: [(upperBound: Decimal, rate: Decimal)]
    }

    // MARK: - Federal

    private static let federalByYear: [Int: TaxBracketData] = [
        2018: TaxBracketData(deduction: 12000, brackets: [
            (9525, 0.10), (38700, 0.12), (82500, 0.22), (157500, 0.24),
            (200000, 0.32), (500000, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2019: TaxBracketData(deduction: 12200, brackets: [
            (9700, 0.10), (39475, 0.12), (84200, 0.22), (160725, 0.24),
            (204100, 0.32), (510300, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2020: TaxBracketData(deduction: 12400, brackets: [
            (9875, 0.10), (40125, 0.12), (85525, 0.22), (163300, 0.24),
            (207350, 0.32), (518400, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2021: TaxBracketData(deduction: 12550, brackets: [
            (9950, 0.10), (40525, 0.12), (86375, 0.22), (164925, 0.24),
            (209425, 0.32), (523600, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2022: TaxBracketData(deduction: 12950, brackets: [
            (10275, 0.10), (41775, 0.12), (89075, 0.22), (170050, 0.24),
            (215950, 0.32), (539900, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2023: TaxBracketData(deduction: 13850, brackets: [
            (11000, 0.10), (44725, 0.12), (95375, 0.22), (182100, 0.24),
            (231250, 0.32), (578125, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2024: TaxBracketData(deduction: 14600, brackets: [
            (11600, 0.10), (47150, 0.12), (100525, 0.22), (191950, 0.24),
            (243725, 0.32), (609350, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2025: TaxBracketData(deduction: 15000, brackets: [
            (11925, 0.10), (48475, 0.12), (103350, 0.22), (197300, 0.24),
            (250525, 0.32), (626350, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
        2026: TaxBracketData(deduction: 15400, brackets: [
            (12250, 0.10), (49850, 0.12), (106400, 0.22), (203150, 0.24),
            (257800, 0.32), (644750, 0.35), (.greatestFiniteMagnitude, 0.37)
        ]),
    ]

    // MARK: - Massachusetts (flat rate, single filer)

    private static let massachusettsByYear: [Int: TaxBracketData] = [
        2018: TaxBracketData(deduction: 0, brackets: [
            (.greatestFiniteMagnitude, 0.0510)
        ]),
        2019: TaxBracketData(deduction: 0, brackets: [
            (.greatestFiniteMagnitude, 0.0505)
        ]),
        2020: TaxBracketData(deduction: 0, brackets: [
            (.greatestFiniteMagnitude, 0.0500)
        ]),
        2021: TaxBracketData(deduction: 0, brackets: [
            (.greatestFiniteMagnitude, 0.0500)
        ]),
        2022: TaxBracketData(deduction: 0, brackets: [
            (.greatestFiniteMagnitude, 0.0500)
        ]),
        2023: TaxBracketData(deduction: 0, brackets: [
            (.greatestFiniteMagnitude, 0.0500)
        ]),
    ]

    // MARK: - California (progressive, single filer)

    private static let californiaByYear: [Int: TaxBracketData] = [
        2024: TaxBracketData(deduction: 0, brackets: [
            (10412, 0.01), (24684, 0.02), (38959, 0.04), (54081, 0.06),
            (68350, 0.08), (349137, 0.093), (418961, 0.103),
            (698271, 0.113), (.greatestFiniteMagnitude, 0.123)
        ]),
        2025: TaxBracketData(deduction: 0, brackets: [
            (10756, 0.01), (25499, 0.02), (40245, 0.04), (55866, 0.06),
            (70606, 0.08), (360659, 0.093), (432787, 0.103),
            (721314, 0.113), (.greatestFiniteMagnitude, 0.123)
        ]),
        2026: TaxBracketData(deduction: 0, brackets: [
            (11080, 0.01), (26270, 0.02), (41460, 0.04), (57555, 0.06),
            (72730, 0.08), (371480, 0.093), (445770, 0.103),
            (742950, 0.113), (.greatestFiniteMagnitude, 0.123)
        ]),
    ]

    // MARK: - Lookup helpers

    private static func closest(in table: [Int: TaxBracketData], to year: Int) -> TaxBracketData {
        if let data = table[year] { return data }
        let closest = table.keys.min(by: { abs($0 - year) < abs($1 - year) })!
        return table[closest]!
    }

    private static func federalData(for year: Int) -> TaxBracketData {
        closest(in: federalByYear, to: year)
    }

    private static func stateData(for year: Int) -> TaxBracketData {
        if year <= 2023 {
            return closest(in: massachusettsByYear, to: year)
        } else {
            return closest(in: californiaByYear, to: year)
        }
    }

    // MARK: - Calculation

    private static func progressiveTax(on taxableIncome: Decimal, brackets: [(upperBound: Decimal, rate: Decimal)]) -> Decimal {
        guard taxableIncome > 0 else { return 0 }
        var tax: Decimal = 0
        var previousBound: Decimal = 0
        for bracket in brackets {
            if taxableIncome <= previousBound { break }
            let taxableInBracket = min(taxableIncome, bracket.upperBound) - previousBound
            tax += taxableInBracket * bracket.rate
            previousBound = bracket.upperBound
        }
        return tax
    }

    static func federalTax(on grossSalary: Decimal, year: Int) -> Decimal {
        let data = federalData(for: year)
        let taxableIncome = max(0, grossSalary - data.deduction)
        return progressiveTax(on: taxableIncome, brackets: data.brackets)
    }

    static func stateTax(on grossSalary: Decimal, year: Int) -> Decimal {
        let data = stateData(for: year)
        let taxableIncome = max(0, grossSalary - data.deduction)
        return progressiveTax(on: taxableIncome, brackets: data.brackets)
    }

    static func estimatedPostTaxSalary(_ grossSalary: Decimal, year: Int) -> Decimal {
        let federal = federalTax(on: grossSalary, year: year)
        let state = stateTax(on: grossSalary, year: year)
        return grossSalary - federal - state
    }
}

struct SimulationInputs: Codable, Equatable {
    var personalYearlyContribution: Double
    var retirementYearlyContribution: Double
    var customReturnRate: Double
    var retirementYear: Int
    var yearlyRetirementExpenses: Double
    var inflationRate: Double
    var stockOptionGrants: [StockOptionGrant]
    var homePurchaseValue: Double
    var homePurchaseYear: Int

    static var defaults: SimulationInputs {
        SimulationInputs(
            personalYearlyContribution: 0,
            retirementYearlyContribution: 0,
            customReturnRate: 10,
            retirementYear: 2060,
            yearlyRetirementExpenses: 60000,
            inflationRate: 3,
            stockOptionGrants: [],
            homePurchaseValue: 0,
            homePurchaseYear: 2030
        )
    }
}

struct SimulationResult {
    var personalSP500: [(Date, Double)]
    var personalCustom: [(Date, Double)]
    var retirementSP500: [(Date, Double)]
    var retirementCustom: [(Date, Double)]
}

enum SimulationEngine {
    static let sp500Rate = 7.0
    static let projectionEndYear = 2084
    static let retirementAccessYear = 2054

    static func run(
        personalStartValue: Double,
        retirementStartValue: Double,
        startYear: Int,
        inputs: SimulationInputs
    ) -> SimulationResult {
        let cal = Calendar.current

        func dateForYear(_ year: Int) -> Date {
            cal.date(from: DateComponents(year: year, month: 1, day: 1))!
        }

        func runScenario(rate: Double) -> (personal: [(Date, Double)], retirement: [(Date, Double)]) {
            var personal = personalStartValue
            var retirement = retirementStartValue
            var personalPoints: [(Date, Double)] = [(dateForYear(startYear), personal)]
            var retirementPoints: [(Date, Double)] = [(dateForYear(startYear), retirement)]
            let r = rate / 100.0

            for year in (startYear + 1)...projectionEndYear {
                let isRetired = year >= inputs.retirementYear

                personal *= (1.0 + r)
                retirement *= (1.0 + r)

                if !isRetired {
                    personal += inputs.personalYearlyContribution
                    retirement += inputs.retirementYearlyContribution
                }

                if isRetired && inputs.yearlyRetirementExpenses > 0 {
                    let yearsIn = year - inputs.retirementYear
                    let inflationMultiplier = pow(1.0 + inputs.inflationRate / 100.0, Double(yearsIn))
                    let adjustedExpenses = inputs.yearlyRetirementExpenses * inflationMultiplier

                    if year < retirementAccessYear {
                        personal -= adjustedExpenses
                    } else {
                        retirement -= adjustedExpenses
                    }
                }

                let hasStockEvent = inputs.stockOptionGrants.contains { $0.proceeds(atYear: year) != 0 }
                let hasHomeEvent = year == inputs.homePurchaseYear && inputs.homePurchaseValue > 0

                if hasStockEvent || hasHomeEvent {
                    personalPoints.append((dateForYear(year), personal))

                    for grant in inputs.stockOptionGrants {
                        personal += grant.proceeds(atYear: year)
                    }
                    if hasHomeEvent {
                        personal -= inputs.homePurchaseValue
                    }

                    let midYear = cal.date(from: DateComponents(year: year, month: 7, day: 1))!
                    personalPoints.append((midYear, personal))
                } else {
                    for grant in inputs.stockOptionGrants {
                        personal += grant.proceeds(atYear: year)
                    }

                    personalPoints.append((dateForYear(year), personal))
                }

                retirementPoints.append((dateForYear(year), retirement))
            }

            return (personalPoints, retirementPoints)
        }

        let sp500 = runScenario(rate: sp500Rate)
        let custom = runScenario(rate: inputs.customReturnRate)

        return SimulationResult(
            personalSP500: sp500.personal,
            personalCustom: custom.personal,
            retirementSP500: sp500.retirement,
            retirementCustom: custom.retirement
        )
    }
}
