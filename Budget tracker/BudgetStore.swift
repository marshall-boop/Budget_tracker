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
    
    private let categoriesKey = "budget_categories"
    private let expensesKey = "budget_expenses"
    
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
    
    func addExpense(amount: Decimal, categoryId: UUID, month: Int, year: Int, note: String = "") {
        let expense = Expense(amount: amount, categoryId: categoryId, month: month, year: year, note: note)
        expenses.append(expense)
        saveExpenses()
    }
    
    func deleteExpense(_ expense: Expense) {
        expenses.removeAll { $0.id == expense.id }
        saveExpenses()
    }
    
    func updateExpense(_ expense: Expense, amount: Decimal, categoryId: UUID, month: Int, year: Int, note: String) {
        if let index = expenses.firstIndex(where: { $0.id == expense.id }) {
            expenses[index].amount = amount
            expenses[index].categoryId = categoryId
            expenses[index].month = month
            expenses[index].year = year
            expenses[index].note = note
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
    
    func filteredExpenses(excluding categoryId: UUID?) -> [Expense] {
        guard let categoryId = categoryId else { return expenses }
        return expenses.filter { $0.categoryId != categoryId }
    }
    
    func filteredExpensesForYear(_ year: Int, excluding categoryId: UUID?) -> [Expense] {
        let yearExpenses = expensesForYear(year)
        guard let categoryId = categoryId else { return yearExpenses }
        return yearExpenses.filter { $0.categoryId != categoryId }
    }
    
    func filteredExpensesForMonth(_ month: Int, year: Int, excluding categoryId: UUID?) -> [Expense] {
        let monthExpenses = expensesForMonth(month, year: year)
        guard let categoryId = categoryId else { return monthExpenses }
        return monthExpenses.filter { $0.categoryId != categoryId }
    }
    
    func filteredTotalForYear(_ year: Int, excluding categoryId: UUID?) -> Decimal {
        filteredExpensesForYear(year, excluding: categoryId).reduce(0) { $0 + $1.amount }
    }
    
    func filteredTotalForMonth(_ month: Int, year: Int, excluding categoryId: UUID?) -> Decimal {
        filteredExpensesForMonth(month, year: year, excluding: categoryId).reduce(0) { $0 + $1.amount }
    }
    
    func filteredMonthlyTotals(for year: Int, excluding categoryId: UUID?) -> [Int: Decimal] {
        var totals: [Int: Decimal] = [:]
        for month in 1...12 {
            totals[month] = filteredTotalForMonth(month, year: year, excluding: categoryId)
        }
        return totals
    }
    
    func filteredSpendingRate(for year: Int, excluding categoryId: UUID?) -> Decimal {
        let current = currentYear
        let currentMo = currentMonth
        
        guard year == current, currentMo > 0 else {
            let yearExpenses = filteredExpensesForYear(year, excluding: categoryId)
            guard !yearExpenses.isEmpty else { return 0 }
            let months = Set(yearExpenses.map { $0.month })
            guard !months.isEmpty else { return 0 }
            let total = filteredTotalForYear(year, excluding: categoryId)
            return total / Decimal(months.count)
        }
        
        return filteredTotalForYear(year, excluding: categoryId) / Decimal(currentMo)
    }
    
    func filteredProjectedYearTotal(for year: Int, excluding categoryId: UUID?) -> Decimal {
        let current = currentYear
        let currentMo = currentMonth
        
        guard year == current else {
            return filteredTotalForYear(year, excluding: categoryId)
        }
        
        let totalSoFar = filteredTotalForYear(year, excluding: categoryId)
        guard currentMo > 0 else { return totalSoFar }
        
        let averagePerMonth = totalSoFar / Decimal(currentMo)
        let remainingMonths = 12 - currentMo
        let projected = totalSoFar + (averagePerMonth * Decimal(remainingMonths))
        
        return projected
    }
    
    func filteredTotalByCategoryForYear(_ year: Int, excluding categoryId: UUID?) -> [(Category, Decimal)] {
        let yearExpenses = filteredExpensesForYear(year, excluding: categoryId)
        var totals: [UUID: Decimal] = [:]
        
        for expense in yearExpenses {
            totals[expense.categoryId, default: 0] += expense.amount
        }
        
        return totals.compactMap { catId, total in
            guard let category = category(for: catId) else { return nil }
            return (category, total)
        }.sorted { $0.1 > $1.1 }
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
