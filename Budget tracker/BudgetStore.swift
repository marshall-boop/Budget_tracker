//
//  BudgetStore.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import Foundation
import SwiftUI

@Observable
class BudgetStore {
    var categories: [Category] = []
    var expenses: [Expense] = []
    var investmentAccounts: [InvestmentAccount] = []
    var trackingInstitutions: [TrackingInstitution] = []
    var monthCompletions: [String: MonthCompletionRecord] = [:]
    
    private let categoriesKey = "budget_categories"
    private let expensesKey = "budget_expenses"
    private let investmentAccountsKey = "budget_investment_accounts"
    private let trackingInstitutionsKey = "budget_tracking_institutions"
    private let monthCompletionsKey = "budget_month_completions"
    
    init() {
        loadData()
        if categories.isEmpty {
            createDefaultCategories()
        }
    }
    
    private func createDefaultCategories() {
        categories = [
            Category(name: "Rent"),
            Category(name: "Groceries"),
            Category(name: "Utilities"),
            Category(name: "Transportation"),
            Category(name: "Entertainment"),
            Category(name: "Dining Out"),
            Category(name: "Healthcare"),
            Category(name: "Other")
        ]
        saveCategories()
    }
    
    func addCategory(name: String) {
        let category = Category(name: name)
        categories.append(category)
        saveCategories()
    }
    
    func deleteCategory(_ category: Category) {
        categories.removeAll { $0.id == category.id }
        expenses.removeAll { $0.categoryId == category.id }
        saveCategories()
        saveExpenses()
    }
    
    func updateCategory(_ category: Category, newName: String) {
        if let index = categories.firstIndex(where: { $0.id == category.id }) {
            categories[index].name = newName
            saveCategories()
        }
    }
    
    func addExpense(amount: Decimal, categoryId: UUID, month: Int, year: Int, note: String = "", dateCreated: Date = Date()) {
        let expense = Expense(amount: amount, categoryId: categoryId, month: month, year: year, note: note, dateCreated: dateCreated)
        expenses.append(expense)
        saveExpenses()
    }
    
    func deleteExpense(_ expense: Expense) {
        expenses.removeAll { $0.id == expense.id }
        saveExpenses()
    }
    
    func updateExpense(_ expense: Expense, amount: Decimal, categoryId: UUID, month: Int, year: Int, note: String, dateCreated: Date? = nil) {
        if let index = expenses.firstIndex(where: { $0.id == expense.id }) {
            expenses[index].amount = amount
            expenses[index].categoryId = categoryId
            expenses[index].month = month
            expenses[index].year = year
            expenses[index].note = note
            if let dateCreated = dateCreated {
                expenses[index].dateCreated = dateCreated
            }
            saveExpenses()
        }
    }
    
    func category(for id: UUID) -> Category? {
        categories.first { $0.id == id }
    }
    
    func expensesForYear(_ year: Int) -> [Expense] {
        expenses.filter { $0.year == year }
    }
    
    func expensesForMonth(_ month: Int, year: Int) -> [Expense] {
        expenses.filter { $0.month == month && $0.year == year }
    }
    
    func totalForMonth(_ month: Int, year: Int) -> Decimal {
        expensesForMonth(month, year: year).reduce(0) { $0 + $1.amount }
    }
    
    func totalForYear(_ year: Int) -> Decimal {
        expensesForYear(year).reduce(0) { $0 + $1.amount }
    }
    
    func totalByCategory(for month: Int, year: Int) -> [(Category, Decimal)] {
        let monthExpenses = expensesForMonth(month, year: year)
        var totals: [UUID: Decimal] = [:]
        
        for expense in monthExpenses {
            totals[expense.categoryId, default: 0] += expense.amount
        }
        
        return totals.compactMap { categoryId, total in
            guard let category = category(for: categoryId) else { return nil }
            return (category, total)
        }.sorted { $0.1 > $1.1 }
    }
    
    var availableYears: [Int] {
        let years = Set(expenses.map { $0.year })
        let currentYear = Calendar.current.component(.year, from: Date())
        return Array(years.union([currentYear])).sorted(by: >)
    }
    
    var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }
    
    var currentMonth: Int {
        Calendar.current.component(.month, from: Date())
    }
    
    func monthlyTotals(for year: Int) -> [Int: Decimal] {
        var totals: [Int: Decimal] = [:]
        for month in 1...12 {
            totals[month] = totalForMonth(month, year: year)
        }
        return totals
    }
    
    func averageMonthlySpending(for year: Int) -> Decimal {
        let yearExpenses = expensesForYear(year)
        guard !yearExpenses.isEmpty else { return 0 }
        
        let months = Set(yearExpenses.map { $0.month })
        guard !months.isEmpty else { return 0 }
        
        let total = totalForYear(year)
        return total / Decimal(months.count)
    }
    
    func projectedYearTotal(for year: Int) -> Decimal {
        let current = currentYear
        let currentMo = currentMonth
        
        guard year == current else {
            return totalForYear(year)
        }
        
        let totalSoFar = totalForYear(year)
        guard currentMo > 0 else { return totalSoFar }
        
        let averagePerMonth = totalSoFar / Decimal(currentMo)
        let remainingMonths = 12 - currentMo
        let projected = totalSoFar + (averagePerMonth * Decimal(remainingMonths))
        
        return projected
    }
    
    func spendingRate(for year: Int) -> Decimal {
        let current = currentYear
        let currentMo = currentMonth
        
        guard year == current, currentMo > 0 else {
            return averageMonthlySpending(for: year)
        }
        
        return totalForYear(year) / Decimal(currentMo)
    }
    
    func yearOverYearChange(from previousYear: Int, to currentYear: Int) -> Decimal? {
        let previousTotal = totalForYear(previousYear)
        guard previousTotal > 0 else { return nil }
        
        let currentTotal = totalForYear(currentYear)
        return ((currentTotal - previousTotal) / previousTotal) * 100
    }
    
    func totalByCategoryForYear(_ year: Int) -> [(Category, Decimal)] {
        let yearExpenses = expensesForYear(year)
        var totals: [UUID: Decimal] = [:]
        
        for expense in yearExpenses {
            totals[expense.categoryId, default: 0] += expense.amount
        }
        
        return totals.compactMap { categoryId, total in
            guard let category = category(for: categoryId) else { return nil }
            return (category, total)
        }.sorted { $0.1 > $1.1 }
    }
    
    var investmentsCategoryId: UUID? {
        categories.first { $0.name.lowercased() == "investments" }?.id
    }
    
    var housingCategoryId: UUID? {
        categories.first { $0.name.lowercased() == "rent and recurring home expenses" }?.id
    }
    
    func filteredExpenses(excluding categoryIds: [UUID]) -> [Expense] {
        guard !categoryIds.isEmpty else { return expenses }
        return expenses.filter { !categoryIds.contains($0.categoryId) }
    }
    
    func filteredExpensesForYear(_ year: Int, excluding categoryIds: [UUID]) -> [Expense] {
        let yearExpenses = expensesForYear(year)
        guard !categoryIds.isEmpty else { return yearExpenses }
        return yearExpenses.filter { !categoryIds.contains($0.categoryId) }
    }
    
    func filteredExpensesForMonth(_ month: Int, year: Int, excluding categoryIds: [UUID]) -> [Expense] {
        let monthExpenses = expensesForMonth(month, year: year)
        guard !categoryIds.isEmpty else { return monthExpenses }
        return monthExpenses.filter { !categoryIds.contains($0.categoryId) }
    }
    
    func filteredTotalForYear(_ year: Int, excluding categoryIds: [UUID]) -> Decimal {
        filteredExpensesForYear(year, excluding: categoryIds).reduce(0) { $0 + $1.amount }
    }
    
    func filteredTotalForMonth(_ month: Int, year: Int, excluding categoryIds: [UUID]) -> Decimal {
        filteredExpensesForMonth(month, year: year, excluding: categoryIds).reduce(0) { $0 + $1.amount }
    }
    
    func filteredMonthlyTotals(for year: Int, excluding categoryIds: [UUID]) -> [Int: Decimal] {
        var totals: [Int: Decimal] = [:]
        for month in 1...12 {
            totals[month] = filteredTotalForMonth(month, year: year, excluding: categoryIds)
        }
        return totals
    }
    
    func filteredSpendingRate(for year: Int, excluding categoryIds: [UUID]) -> Decimal {
        let current = currentYear
        let currentMo = currentMonth
        
        guard year == current, currentMo > 0 else {
            let yearExpenses = filteredExpensesForYear(year, excluding: categoryIds)
            guard !yearExpenses.isEmpty else { return 0 }
            let months = Set(yearExpenses.map { $0.month })
            guard !months.isEmpty else { return 0 }
            let total = filteredTotalForYear(year, excluding: categoryIds)
            return total / Decimal(months.count)
        }
        
        return filteredTotalForYear(year, excluding: categoryIds) / Decimal(currentMo)
    }
    
    func filteredProjectedYearTotal(for year: Int, excluding categoryIds: [UUID]) -> Decimal {
        let current = currentYear
        let currentMo = currentMonth
        
        guard year == current else {
            return filteredTotalForYear(year, excluding: categoryIds)
        }
        
        let totalSoFar = filteredTotalForYear(year, excluding: categoryIds)
        guard currentMo > 0 else { return totalSoFar }
        
        let averagePerMonth = totalSoFar / Decimal(currentMo)
        let remainingMonths = 12 - currentMo
        let projected = totalSoFar + (averagePerMonth * Decimal(remainingMonths))
        
        return projected
    }
    
    func filteredTotalByCategoryForYear(_ year: Int, excluding categoryIds: [UUID]) -> [(Category, Decimal)] {
        let yearExpenses = filteredExpensesForYear(year, excluding: categoryIds)
        var totals: [UUID: Decimal] = [:]
        
        for expense in yearExpenses {
            totals[expense.categoryId, default: 0] += expense.amount
        }
        
        return totals.compactMap { catId, total in
            guard let category = category(for: catId) else { return nil }
            return (category, total)
        }.sorted { $0.1 > $1.1 }
    }
    
    // MARK: - Tracking Institutions
    
    func institutionsForMonth(_ month: Int, year: Int) -> [TrackingInstitution] {
        trackingInstitutions
            .filter { $0.isActive(month: month, year: year) }
            .sorted { $0.sortOrder < $1.sortOrder }
    }
    
    func addTrackingInstitution(name: String, month: Int, year: Int) {
        let maxOrder = trackingInstitutions.map(\.sortOrder).max() ?? -1
        let institution = TrackingInstitution(name: name, sortOrder: maxOrder + 1, addedMonth: month, addedYear: year)
        trackingInstitutions.append(institution)
        saveTrackingInstitutions()
    }
    
    func deleteTrackingInstitution(_ institution: TrackingInstitution, fromMonth month: Int, year: Int) {
        guard let index = trackingInstitutions.firstIndex(where: { $0.id == institution.id }) else { return }
        
        let addedAt = institution.addedYear * 12 + institution.addedMonth
        let removedAt = year * 12 + month
        
        if removedAt <= addedAt {
            trackingInstitutions.remove(at: index)
            for key in monthCompletions.keys {
                monthCompletions[key]?.completedInstitutionIds.remove(institution.id)
            }
        } else {
            trackingInstitutions[index].removedMonth = month
            trackingInstitutions[index].removedYear = year
            for key in monthCompletions.keys {
                let parts = key.split(separator: "-")
                if parts.count == 2, let ky = Int(parts[0]), let km = Int(parts[1]) {
                    let keyAt = ky * 12 + km
                    if keyAt >= removedAt {
                        monthCompletions[key]?.completedInstitutionIds.remove(institution.id)
                    }
                }
            }
        }
        
        saveTrackingInstitutions()
        saveMonthCompletions()
    }
    
    func renameTrackingInstitution(_ institution: TrackingInstitution, newName: String) {
        if let index = trackingInstitutions.firstIndex(where: { $0.id == institution.id }) {
            trackingInstitutions[index].name = newName
            saveTrackingInstitutions()
        }
    }
    
    private func monthKey(_ month: Int, _ year: Int) -> String {
        "\(year)-\(month)"
    }
    
    func isInstitutionCompleted(_ institutionId: UUID, month: Int, year: Int) -> Bool {
        let key = monthKey(month, year)
        return monthCompletions[key]?.completedInstitutionIds.contains(institutionId) ?? false
    }
    
    func toggleInstitutionCompletion(_ institutionId: UUID, month: Int, year: Int) {
        let key = monthKey(month, year)
        if monthCompletions[key] == nil {
            monthCompletions[key] = MonthCompletionRecord()
        }
        if monthCompletions[key]!.completedInstitutionIds.contains(institutionId) {
            monthCompletions[key]!.completedInstitutionIds.remove(institutionId)
        } else {
            monthCompletions[key]!.completedInstitutionIds.insert(institutionId)
        }
        saveMonthCompletions()
    }
    
    func allInstitutionsCompleted(month: Int, year: Int) -> Bool {
        let active = institutionsForMonth(month, year: year)
        guard !active.isEmpty else { return false }
        let key = monthKey(month, year)
        guard let record = monthCompletions[key] else { return false }
        return active.allSatisfy { record.completedInstitutionIds.contains($0.id) }
    }
    
    func completedInstitutionCount(month: Int, year: Int) -> Int {
        let active = institutionsForMonth(month, year: year)
        let key = monthKey(month, year)
        guard let record = monthCompletions[key] else { return 0 }
        return active.filter { record.completedInstitutionIds.contains($0.id) }.count
    }
    
    // MARK: - Investment Accounts

    func addInvestmentAccount(_ account: InvestmentAccount) {
        investmentAccounts.append(account)
        saveInvestmentAccounts()
    }

    func updateInvestmentAccount(_ account: InvestmentAccount) {
        if let index = investmentAccounts.firstIndex(where: { $0.id == account.id }) {
            investmentAccounts[index] = account
            saveInvestmentAccounts()
        }
    }

    func deleteInvestmentAccount(_ account: InvestmentAccount) {
        investmentAccounts.removeAll { $0.id == account.id }
        saveInvestmentAccounts()
    }

    func addSnapshot(to accountId: UUID, snapshot: AccountSnapshot) {
        if let index = investmentAccounts.firstIndex(where: { $0.id == accountId }) {
            investmentAccounts[index].snapshots.append(snapshot)
            saveInvestmentAccounts()
        }
    }

    func deleteSnapshot(from accountId: UUID, snapshotId: UUID) {
        if let index = investmentAccounts.firstIndex(where: { $0.id == accountId }) {
            investmentAccounts[index].snapshots.removeAll { $0.id == snapshotId }
            saveInvestmentAccounts()
        }
    }

    var aggregatedInvestmentDataPoints: [(Date, Decimal)] {
        guard !investmentAccounts.isEmpty else { return [] }

        var allDates = Set<Date>()
        for account in investmentAccounts {
            for point in account.allDataPoints {
                allDates.insert(Calendar.current.startOfDay(for: point.date))
            }
        }

        let sortedDates = allDates.sorted()
        guard !sortedDates.isEmpty else { return [] }

        return sortedDates.map { date in
            let sum = investmentAccounts.reduce(Decimal.zero) { total, account in
                total + account.interpolatedValue(at: date)
            }
            return (date, sum)
        }
    }

    var retirementAccounts: [InvestmentAccount] {
        investmentAccounts.filter { $0.isRetirement }
    }

    var aggregatedRetirementDataPoints: [(Date, Decimal)] {
        let accounts = retirementAccounts
        guard !accounts.isEmpty else { return [] }

        var allDates = Set<Date>()
        for account in accounts {
            for point in account.allDataPoints {
                allDates.insert(Calendar.current.startOfDay(for: point.date))
            }
        }

        let sortedDates = allDates.sorted()
        guard !sortedDates.isEmpty else { return [] }

        return sortedDates.map { date in
            let sum = accounts.reduce(Decimal.zero) { total, account in
                total + account.interpolatedValue(at: date)
            }
            return (date, sum)
        }
    }

    var totalRetirementValue: Decimal {
        retirementAccounts.reduce(Decimal.zero) { total, account in
            let latest = account.allDataPoints.last?.amount ?? 0
            return total + latest
        }
    }

    var brokerageAccounts: [InvestmentAccount] {
        investmentAccounts.filter { !$0.isRetirement }
    }

    var aggregatedBrokerageDataPoints: [(Date, Decimal)] {
        let accounts = brokerageAccounts
        guard !accounts.isEmpty else { return [] }

        var allDates = Set<Date>()
        for account in accounts {
            for point in account.allDataPoints {
                allDates.insert(Calendar.current.startOfDay(for: point.date))
            }
        }

        let sortedDates = allDates.sorted()
        guard !sortedDates.isEmpty else { return [] }

        return sortedDates.map { date in
            let sum = accounts.reduce(Decimal.zero) { total, account in
                total + account.interpolatedValue(at: date)
            }
            return (date, sum)
        }
    }

    var totalBrokerageValue: Decimal {
        brokerageAccounts.reduce(Decimal.zero) { total, account in
            let latest = account.allDataPoints.last?.amount ?? 0
            return total + latest
        }
    }

    var totalInvestmentValue: Decimal {
        investmentAccounts.reduce(Decimal.zero) { total, account in
            let latest = account.allDataPoints.last?.amount ?? 0
            return total + latest
        }
    }

    private func saveTrackingInstitutions() {
        if let data = try? JSONEncoder().encode(trackingInstitutions) {
            UserDefaults.standard.set(data, forKey: trackingInstitutionsKey)
        }
    }
    
    private func saveMonthCompletions() {
        if let data = try? JSONEncoder().encode(monthCompletions) {
            UserDefaults.standard.set(data, forKey: monthCompletionsKey)
        }
    }
    
    private func saveInvestmentAccounts() {
        if let data = try? JSONEncoder().encode(investmentAccounts) {
            UserDefaults.standard.set(data, forKey: investmentAccountsKey)
        }
    }

    private func saveCategories() {
        if let data = try? JSONEncoder().encode(categories) {
            UserDefaults.standard.set(data, forKey: categoriesKey)
        }
    }
    
    private func saveExpenses() {
        if let data = try? JSONEncoder().encode(expenses) {
            UserDefaults.standard.set(data, forKey: expensesKey)
        }
    }
    
    private func loadData() {
        if let data = UserDefaults.standard.data(forKey: categoriesKey),
           let decoded = try? JSONDecoder().decode([Category].self, from: data) {
            categories = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: expensesKey),
           let decoded = try? JSONDecoder().decode([Expense].self, from: data) {
            expenses = decoded
        }

        if let data = UserDefaults.standard.data(forKey: investmentAccountsKey),
           let decoded = try? JSONDecoder().decode([InvestmentAccount].self, from: data) {
            investmentAccounts = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: trackingInstitutionsKey),
           let decoded = try? JSONDecoder().decode([TrackingInstitution].self, from: data) {
            trackingInstitutions = decoded
        }
        
        if let data = UserDefaults.standard.data(forKey: monthCompletionsKey),
           let decoded = try? JSONDecoder().decode([String: MonthCompletionRecord].self, from: data) {
            monthCompletions = decoded
        }
    }
    
    func exportToCSV() -> String {
        var csv = "Type,ID,Name,Amount,CategoryID,CategoryName,Month,Year,Note,DateCreated\n"
        
        for category in categories {
            let line = "CATEGORY,\(category.id.uuidString),\"\(escapeCSV(category.name))\",,,,,,,"
            csv += line + "\n"
        }
        
        let dateFormatter = ISO8601DateFormatter()
        for expense in expenses {
            let categoryName = category(for: expense.categoryId)?.name ?? ""
            let line = "EXPENSE,\(expense.id.uuidString),,\(expense.amount),\(expense.categoryId.uuidString),\"\(escapeCSV(categoryName))\",\(expense.month),\(expense.year),\"\(escapeCSV(expense.note))\",\(dateFormatter.string(from: expense.dateCreated))"
            csv += line + "\n"
        }
        
        return csv
    }
    
    private func escapeCSV(_ string: String) -> String {
        string.replacingOccurrences(of: "\"", with: "\"\"")
    }
    
    func importFromCSV(_ csvContent: String, replaceExisting: Bool) throws {
        let lines = csvContent.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        
        guard lines.count >= 2 else {
            throw ImportError.invalidFormat("CSV file must have a header row and at least one data row")
        }
        
        let header = lines[0].lowercased()
        guard header.contains("type") && header.contains("id") else {
            throw ImportError.invalidFormat("Invalid CSV format. Expected export format with Type and ID columns.")
        }
        
        var importedCategories: [Category] = []
        var importedExpenses: [Expense] = []
        var categoryIdMap: [UUID: UUID] = [:]
        
        let dateFormatter = ISO8601DateFormatter()
        
        for lineIndex in 1..<lines.count {
            let line = lines[lineIndex]
            let values = parseCSVLine(line)
            
            guard values.count >= 2 else { continue }
            
            let type = values[0].uppercased()
            
            if type == "CATEGORY" {
                guard values.count >= 3 else { continue }
                guard let originalId = UUID(uuidString: values[1]) else { continue }
                let name = values[2]
                
                if let existingCategory = categories.first(where: { $0.name.lowercased() == name.lowercased() }) {
                    categoryIdMap[originalId] = existingCategory.id
                } else {
                    let newCategory = Category(name: name)
                    importedCategories.append(newCategory)
                    categoryIdMap[originalId] = newCategory.id
                }
            } else if type == "EXPENSE" {
                guard values.count >= 10 else { continue }
                
                guard let amount = Decimal(string: values[3]) else { continue }
                guard let originalCategoryId = UUID(uuidString: values[4]) else { continue }
                guard let month = Int(values[6]), month >= 1, month <= 12 else { continue }
                guard let year = Int(values[7]) else { continue }
                let note = values.count > 8 ? values[8] : ""
                let dateCreated = values.count > 9 ? (dateFormatter.date(from: values[9]) ?? Date()) : Date()
                
                guard let mappedCategoryId = categoryIdMap[originalCategoryId] else { continue }
                
                let expense = Expense(
                    amount: amount,
                    categoryId: mappedCategoryId,
                    month: month,
                    year: year,
                    note: note,
                    dateCreated: dateCreated
                )
                importedExpenses.append(expense)
            }
        }
        
        if replaceExisting {
            categories = []
            expenses = []
        }
        
        for category in importedCategories {
            if !categories.contains(where: { $0.id == category.id }) {
                categories.append(category)
            }
        }
        
        for expense in importedExpenses {
            expenses.append(expense)
        }
        
        saveCategories()
        saveExpenses()
    }
    
    private func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var currentField = ""
        var inQuotes = false
        
        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                result.append(currentField.trimmingCharacters(in: .whitespaces))
                currentField = ""
            } else {
                currentField.append(char)
            }
        }
        result.append(currentField.trimmingCharacters(in: .whitespaces))
        
        return result
    }
    
    func clearAllData() {
        categories = []
        expenses = []
        saveCategories()
        saveExpenses()
        createDefaultCategories()
    }
    
    enum ImportError: LocalizedError {
        case invalidFormat(String)
        case parseError(String)
        
        var errorDescription: String? {
            switch self {
            case .invalidFormat(let message): return message
            case .parseError(let message): return message
            }
        }
    }
}
