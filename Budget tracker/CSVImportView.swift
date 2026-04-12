//
//  CSVImportView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI
import UniformTypeIdentifiers

struct CSVImportView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: BudgetStore
    
    @State private var importState: ImportState = .selectFile
    @State private var csvData: CSVData?
    @State private var categoryMappings: [String: CategoryMapping] = [:]
    @State private var errorMessage: String?
    @State private var importSummary: ImportSummary?
    @State private var duplicateCandidates: [DuplicateCandidate] = []
    @State private var nonDuplicateRows: [PendingExpense] = []
    
    enum ImportState {
        case selectFile
        case mapCategories
        case reviewDuplicates
        case importing
        case complete
        case error
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            Divider()
            
            switch importState {
            case .selectFile:
                selectFileView
            case .mapCategories:
                mapCategoriesView
            case .reviewDuplicates:
                reviewDuplicatesView
            case .importing:
                importingView
            case .complete:
                completeView
            case .error:
                errorView
            }
        }
        .frame(minWidth: 550, minHeight: 450)
    }
    
    private var header: some View {
        HStack {
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            Spacer()
            
            Text("Import Expenses from CSV")
                .font(.headline)
            
            Spacer()
            
            if importState == .mapCategories {
                Button("Import") {
                    performImport()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canImport)
            } else if importState == .reviewDuplicates {
                Button("Continue Import") {
                    finalizeImportAfterReview()
                }
                .keyboardShortcut(.defaultAction)
            } else if importState == .complete {
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            } else {
                Button("") { }
                    .hidden()
            }
        }
        .padding()
        .background(Color(nsColor: .windowBackgroundColor))
    }
    
    private var selectFileView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "doc.text")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)
            
            Text("Select a CSV File")
                .font(.title2.weight(.semibold))
            
            Text("Two CSV formats are supported:\ntransaction rows or category columns (see examples below)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            
            Button {
                selectFile()
            } label: {
                Label("Choose CSV File", systemImage: "folder")
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.borderedProminent)
            
            csvFormatHelp
            
            Spacer()
        }
        .padding()
    }
    
    private var csvFormatHelp: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Format 1: Transaction Rows")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Date,Category,Amount,Note")
                    Text("1/15/2026,Groceries,450.50,Weekly shop")
                    Text("2/1/2026,Rent,1500,")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
            }
            
            Divider()
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Format 2: Category Columns")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Month,Rent,Groceries,Utilities")
                    Text("January 2026,1500,450.50,125")
                    Text("2/2026,1500,,150")
                }
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.tertiary)
            }
            
            Text("Date formats: \"1/15/2026\", \"1/2026\", \"January 2026\", \"2026-01-15\", etc.")
                .font(.caption2)
                .foregroundStyle(.quaternary)
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private var mapCategoriesView: some View {
        VStack(spacing: 16) {
            if let csvData = csvData {
                Text("Map CSV categories to your budget categories")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.top)
                
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(csvData.categories, id: \.self) { csvCategory in
                            CategoryMappingRow(
                                csvCategory: csvCategory,
                                mapping: Binding(
                                    get: { categoryMappings[csvCategory] ?? .createNew },
                                    set: { categoryMappings[csvCategory] = $0 }
                                ),
                                existingCategories: store.categories
                            )
                        }
                    }
                    .padding()
                }
                
                previewSection(csvData: csvData)
            }
        }
    }
    
    private func previewSection(csvData: CSVData) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            
            HStack {
                Text("Preview:")
                    .font(.subheadline.weight(.medium))
                
                Spacer()
                
                Text("\(csvData.rows.count) rows, \(csvData.categories.count) categories")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            let expenseCount = countExpensesToImport(csvData: csvData)
            Text("\(expenseCount) expenses will be imported")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    private var importingView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            ProgressView()
                .scaleEffect(1.5)
            
            Text("Importing expenses...")
                .font(.title3)
            
            Spacer()
        }
    }
    
    private var completeView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            
            Text("Import Complete")
                .font(.title2.weight(.semibold))
            
            if let summary = importSummary {
                VStack(spacing: 8) {
                    Text("\(summary.expensesImported) expenses imported")
                        .font(.headline)
                    
                    if summary.categoriesCreated > 0 {
                        Text("\(summary.categoriesCreated) new categories created")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    
                    if summary.rowsSkipped > 0 {
                        Text("\(summary.rowsSkipped) empty cells skipped")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    
                    if summary.duplicatesSkipped > 0 {
                        Text("\(summary.duplicatesSkipped) duplicates skipped")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            
            Spacer()
        }
    }
    
    private var errorView: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.red)
            
            Text("Import Error")
                .font(.title2.weight(.semibold))
            
            if let error = errorMessage {
                Text(error)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            
            Button("Try Again") {
                importState = .selectFile
                errorMessage = nil
                csvData = nil
                categoryMappings = [:]
            }
            .buttonStyle(.borderedProminent)
            
            Spacer()
        }
        .padding()
    }
    
    private var reviewDuplicatesView: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                Text("\(duplicateCandidates.count) potential duplicate(s) found")
                    .font(.subheadline.weight(.medium))
                
                Spacer()
                
                Button("Include All & Import") {
                    for i in duplicateCandidates.indices {
                        duplicateCandidates[i].include = true
                    }
                    finalizeImportAfterReview()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
                .font(.caption)
                
                Button("Exclude All & Import") {
                    for i in duplicateCandidates.indices {
                        duplicateCandidates[i].include = false
                    }
                    finalizeImportAfterReview()
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
                .font(.caption)
            }
            .padding()
            .background(Color.orange.opacity(0.1))
            
            Divider()
            
            if !nonDuplicateRows.isEmpty {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                        .font(.caption)
                    Text("\(nonDuplicateRows.count) expense(s) with no duplicates will be imported automatically")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal)
                .padding(.vertical, 8)
                
                Divider()
            }
            
            ScrollView {
                VStack(spacing: 12) {
                    ForEach(duplicateCandidates.indices, id: \.self) { index in
                        DuplicateReviewRow(
                            candidate: $duplicateCandidates[index],
                            storeLookup: { store.category(for: $0)?.name ?? "Unknown" }
                        )
                    }
                }
                .padding()
            }
        }
    }
    
    private var canImport: Bool {
        guard let csvData = csvData else { return false }
        return csvData.categories.allSatisfy { category in
            if let mapping = categoryMappings[category] {
                switch mapping {
                case .existing:
                    return true
                case .createNew:
                    return true
                }
            }
            return true
        }
    }
    
    private func selectFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.commaSeparatedText, UTType(filenameExtension: "csv")!]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        
        panel.begin { response in
            if response == .OK, let url = panel.url {
                parseCSV(at: url)
            }
        }
    }
    
    private func parseCSV(at url: URL) {
        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            let lines = content.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            
            guard lines.count >= 2 else {
                errorMessage = "CSV file must have at least a header row and one data row"
                importState = .error
                return
            }
            
            let headerLine = lines[0]
            let headers = parseCSVLine(headerLine)
            
            guard headers.count >= 2 else {
                errorMessage = "CSV must have at least two columns"
                importState = .error
                return
            }
            
            if isTransactionFormat(headers: headers) {
                parseTransactionCSV(headers: headers, lines: lines)
            } else {
                parseCategoryColumnsCSV(headers: headers, lines: lines)
            }
            
        } catch {
            errorMessage = "Failed to read CSV file: \(error.localizedDescription)"
            importState = .error
        }
    }
    
    private func isTransactionFormat(headers: [String]) -> Bool {
        guard headers.count >= 3 else { return false }
        let normalizedHeaders = headers.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        let dateKeywords = ["date", "transaction date", "trans date", "transaction_date"]
        let categoryKeywords = ["category", "type", "description", "cat"]
        let amountKeywords = ["amount", "total", "cost", "price", "value"]
        
        let hasDate = normalizedHeaders.contains { header in dateKeywords.contains(where: { header.contains($0) }) }
        let hasCategory = normalizedHeaders.contains { header in categoryKeywords.contains(where: { header.contains($0) }) }
        let hasAmount = normalizedHeaders.contains { header in amountKeywords.contains(where: { header.contains($0) }) }
        
        return hasDate && hasCategory && hasAmount
    }
    
    private func parseTransactionCSV(headers: [String], lines: [String]) {
        let normalizedHeaders = headers.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        
        let dateKeywords = ["date", "transaction date", "trans date", "transaction_date"]
        let categoryKeywords = ["category", "type", "description", "cat"]
        let amountKeywords = ["amount", "total", "cost", "price", "value"]
        let noteKeywords = ["note", "notes", "memo", "comment", "comments"]
        
        guard let dateCol = normalizedHeaders.firstIndex(where: { header in dateKeywords.contains(where: { header.contains($0) }) }),
              let catCol = normalizedHeaders.firstIndex(where: { header in categoryKeywords.contains(where: { header.contains($0) }) }),
              let amtCol = normalizedHeaders.firstIndex(where: { header in amountKeywords.contains(where: { header.contains($0) }) }) else {
            errorMessage = "Could not identify date, category, and amount columns"
            importState = .error
            return
        }
        
        let noteCol = normalizedHeaders.firstIndex(where: { header in noteKeywords.contains(where: { header.contains($0) }) })
        
        var categoriesSet: Set<String> = []
        var rows: [CSVRow] = []
        
        for lineIndex in 1..<lines.count {
            let values = parseCSVLine(lines[lineIndex])
            let maxCol = max(dateCol, catCol, amtCol)
            guard values.count > maxCol else { continue }
            
            let dateString = values[dateCol].trimmingCharacters(in: .whitespaces)
            let categoryName = values[catCol].trimmingCharacters(in: .whitespaces)
            let amountString = values[amtCol].trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: "$", with: "")
                .replacingOccurrences(of: ",", with: "")
            
            guard !dateString.isEmpty, !categoryName.isEmpty, !amountString.isEmpty else { continue }
            
            guard let (month, year) = parseTransactionDate(dateString) else {
                errorMessage = "Could not parse date '\(dateString)' on row \(lineIndex + 1). Expected formats: 'M/D/YYYY', 'M/YYYY', 'January 2026', etc."
                importState = .error
                return
            }
            
            guard var amount = Decimal(string: amountString) else {
                errorMessage = "Could not parse amount '\(values[amtCol])' on row \(lineIndex + 1)"
                importState = .error
                return
            }
            amount = -amount
            
            var notes: [String: String] = [:]
            if let noteCol = noteCol, noteCol < values.count {
                let noteText = values[noteCol].trimmingCharacters(in: .whitespaces)
                if !noteText.isEmpty {
                    notes[categoryName] = noteText
                }
            }
            
            var dates: [String: Date] = [:]
            if let fullDate = parseFullDate(dateString) {
                dates[categoryName] = fullDate
            }
            
            categoriesSet.insert(categoryName)
            rows.append(CSVRow(month: month, year: year, expenses: [categoryName: amount], notes: notes, dates: dates))
        }
        
        let categories = categoriesSet.sorted()
        csvData = CSVData(categories: categories, rows: rows)
        
        for category in categories {
            if let existingCategory = store.categories.first(where: { $0.name.lowercased() == category.lowercased() }) {
                categoryMappings[category] = .existing(existingCategory.id)
            } else {
                categoryMappings[category] = .createNew
            }
        }
        
        importState = .mapCategories
    }
    
    private func parseCategoryColumnsCSV(headers: [String], lines: [String]) {
        let categories = Array(headers.dropFirst())
        
        var rows: [CSVRow] = []
        for lineIndex in 1..<lines.count {
            let line = lines[lineIndex]
            let values = parseCSVLine(line)
            
            guard let monthYearString = values.first, !monthYearString.isEmpty else {
                continue
            }
            
            guard let (month, year) = parseMonthYear(monthYearString) else {
                errorMessage = "Could not parse date '\(monthYearString)' on row \(lineIndex + 1). Expected format: 'January 2026'"
                importState = .error
                return
            }
            
            var expenses: [String: Decimal] = [:]
            for (index, category) in categories.enumerated() {
                let valueIndex = index + 1
                if valueIndex < values.count {
                    let valueString = values[valueIndex].trimmingCharacters(in: .whitespaces)
                    if !valueString.isEmpty, var amount = Decimal(string: valueString.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "")) {
                        amount = -amount
                        expenses[category] = amount
                    }
                }
            }
            
            if !expenses.isEmpty {
                rows.append(CSVRow(month: month, year: year, expenses: expenses))
            }
        }
        
        csvData = CSVData(categories: categories, rows: rows)
        
        for category in categories {
            if let existingCategory = store.categories.first(where: { $0.name.lowercased() == category.lowercased() }) {
                categoryMappings[category] = .existing(existingCategory.id)
            } else {
                categoryMappings[category] = .createNew
            }
        }
        
        importState = .mapCategories
    }
    
    private func parseFullDate(_ string: String) -> Date? {
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        let cal = Calendar.current
        
        if trimmed.contains("/") {
            let parts = trimmed.components(separatedBy: "/")
            if parts.count == 3,
               let month = Int(parts[0].trimmingCharacters(in: .whitespaces)),
               let day = Int(parts[1].trimmingCharacters(in: .whitespaces)),
               let rawYear = Int(parts[2].trimmingCharacters(in: .whitespaces)),
               month >= 1, month <= 12 {
                let year = rawYear < 100 ? 2000 + rawYear : rawYear
                return cal.date(from: DateComponents(year: year, month: month, day: day))
            }
        }
        
        if trimmed.contains("-") {
            let parts = trimmed.components(separatedBy: "-")
            if parts.count == 3,
               let year = Int(parts[0].trimmingCharacters(in: .whitespaces)),
               let month = Int(parts[1].trimmingCharacters(in: .whitespaces)),
               let day = Int(parts[2].trimmingCharacters(in: .whitespaces)),
               month >= 1, month <= 12 {
                return cal.date(from: DateComponents(year: year, month: month, day: day))
            }
        }
        
        return nil
    }
    
    private func parseTransactionDate(_ string: String) -> (month: Int, year: Int)? {
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        
        if trimmed.contains("/") {
            let parts = trimmed.components(separatedBy: "/")
            if parts.count == 3,
               let month = Int(parts[0].trimmingCharacters(in: .whitespaces)),
               let year = Int(parts[2].trimmingCharacters(in: .whitespaces)),
               month >= 1 && month <= 12 {
                let resolvedYear = year < 100 ? 2000 + year : year
                return (month, resolvedYear)
            }
            if parts.count == 2,
               let month = Int(parts[0].trimmingCharacters(in: .whitespaces)),
               let year = Int(parts[1].trimmingCharacters(in: .whitespaces)),
               month >= 1 && month <= 12 {
                let resolvedYear = year < 100 ? 2000 + year : year
                return (month, resolvedYear)
            }
        }
        
        if trimmed.contains("-") {
            let parts = trimmed.components(separatedBy: "-")
            if parts.count == 3,
               let year = Int(parts[0].trimmingCharacters(in: .whitespaces)),
               let month = Int(parts[1].trimmingCharacters(in: .whitespaces)),
               month >= 1 && month <= 12 {
                return (month, year)
            }
            if parts.count == 2,
               let month = Int(parts[0].trimmingCharacters(in: .whitespaces)),
               let year = Int(parts[1].trimmingCharacters(in: .whitespaces)),
               month >= 1 && month <= 12 {
                let resolvedYear = year < 100 ? 2000 + year : year
                return (month, resolvedYear)
            }
        }
        
        return parseMonthYear(trimmed)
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
    
    private func parseMonthYear(_ string: String) -> (month: Int, year: Int)? {
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        
        // Try parsing "M/YYYY" or "MM/YYYY" format (e.g., "2/2026" or "12/2026")
        if trimmed.contains("/") {
            let slashComponents = trimmed.components(separatedBy: "/")
            if slashComponents.count == 2,
               let month = Int(slashComponents[0].trimmingCharacters(in: .whitespaces)),
               let year = Int(slashComponents[1].trimmingCharacters(in: .whitespaces)),
               month >= 1 && month <= 12 {
                return (month, year)
            }
        }
        
        // Try parsing "M-YYYY" or "MM-YYYY" format (e.g., "2-2026" or "12-2026")
        if trimmed.contains("-") {
            let dashComponents = trimmed.components(separatedBy: "-")
            if dashComponents.count == 2,
               let month = Int(dashComponents[0].trimmingCharacters(in: .whitespaces)),
               let year = Int(dashComponents[1].trimmingCharacters(in: .whitespaces)),
               month >= 1 && month <= 12 {
                return (month, year)
            }
        }
        
        // Try parsing "Month YYYY" format (e.g., "January 2026" or "Jan 2026")
        let components = trimmed.components(separatedBy: " ")
        guard components.count >= 2 else { return nil }
        
        let monthString = components[0]
        let yearString = components[components.count - 1]
        
        guard let year = Int(yearString) else { return nil }
        
        let monthSymbols = Calendar.current.monthSymbols
        let shortMonthSymbols = Calendar.current.shortMonthSymbols
        
        if let monthIndex = monthSymbols.firstIndex(where: { $0.lowercased() == monthString.lowercased() }) {
            return (monthIndex + 1, year)
        }
        
        if let monthIndex = shortMonthSymbols.firstIndex(where: { $0.lowercased() == monthString.lowercased() }) {
            return (monthIndex + 1, year)
        }
        
        if let monthNum = Int(monthString), monthNum >= 1 && monthNum <= 12 {
            return (monthNum, year)
        }
        
        return nil
    }
    
    private func countExpensesToImport(csvData: CSVData) -> Int {
        var count = 0
        for row in csvData.rows {
            count += row.expenses.count
        }
        return count
    }
    
    private func buildCategoryIdMap() -> (map: [String: UUID], created: Int) {
        var categoryIdMap: [String: UUID] = [:]
        var categoriesCreated = 0
        
        guard let csvData = csvData else { return (categoryIdMap, 0) }
        
        for csvCategory in csvData.categories {
            let mapping = categoryMappings[csvCategory] ?? .createNew
            
            switch mapping {
            case .existing(let id):
                categoryIdMap[csvCategory] = id
            case .createNew:
                store.addCategory(name: csvCategory)
                if let newCategory = store.categories.last {
                    categoryIdMap[csvCategory] = newCategory.id
                    categoriesCreated += 1
                }
            }
        }
        
        return (categoryIdMap, categoriesCreated)
    }
    
    private func performImport() {
        guard let csvData = csvData else { return }
        
        let result = buildCategoryIdMap()
        let categoryIdMap = result.map
        let categoriesCreated = result.created
        
        var pendingDuplicates: [DuplicateCandidate] = []
        var safePending: [PendingExpense] = []
        var rowsSkipped = 0
        
        for row in csvData.rows {
            for (categoryName, amount) in row.expenses {
                guard let categoryId = categoryIdMap[categoryName] else {
                    rowsSkipped += 1
                    continue
                }
                
                let note = row.notes[categoryName] ?? ""
                let dateCreated = row.dates[categoryName] ?? Date()
                let pending = PendingExpense(
                    amount: amount, categoryId: categoryId, categoryName: categoryName,
                    month: row.month, year: row.year, note: note, dateCreated: dateCreated
                )
                
                let matches = store.expensesForMonth(row.month, year: row.year).filter { existing in
                    existing.amount == amount ||
                    existing.amount == -amount
                }
                
                if matches.isEmpty {
                    safePending.append(pending)
                } else {
                    pendingDuplicates.append(DuplicateCandidate(pending: pending, matchingExpenses: matches))
                }
            }
        }
        
        if pendingDuplicates.isEmpty {
            importState = .importing
            var expensesImported = 0
            for p in safePending {
                store.addExpense(amount: p.amount, categoryId: p.categoryId, month: p.month, year: p.year, note: p.note, dateCreated: p.dateCreated)
                expensesImported += 1
            }
            importSummary = ImportSummary(
                expensesImported: expensesImported, categoriesCreated: categoriesCreated,
                rowsSkipped: rowsSkipped, duplicatesSkipped: 0
            )
            importState = .complete
        } else {
            nonDuplicateRows = safePending
            duplicateCandidates = pendingDuplicates
            importState = .reviewDuplicates
        }
    }
    
    private func finalizeImportAfterReview() {
        importState = .importing
        
        var expensesImported = 0
        for p in nonDuplicateRows {
            store.addExpense(amount: p.amount, categoryId: p.categoryId, month: p.month, year: p.year, note: p.note, dateCreated: p.dateCreated)
            expensesImported += 1
        }
        
        var duplicatesSkipped = 0
        for candidate in duplicateCandidates {
            if candidate.include {
                let p = candidate.pending
                store.addExpense(amount: p.amount, categoryId: p.categoryId, month: p.month, year: p.year, note: p.note, dateCreated: p.dateCreated)
                expensesImported += 1
            } else {
                duplicatesSkipped += 1
            }
        }
        
        importSummary = ImportSummary(
            expensesImported: expensesImported, categoriesCreated: 0,
            rowsSkipped: 0, duplicatesSkipped: duplicatesSkipped
        )
        importState = .complete
    }
}

enum CategoryMapping: Equatable {
    case existing(UUID)
    case createNew
}

struct CSVData {
    let categories: [String]
    let rows: [CSVRow]
}

struct CSVRow {
    let month: Int
    let year: Int
    let expenses: [String: Decimal]
    var notes: [String: String] = [:]
    var dates: [String: Date] = [:]
}

struct ImportSummary {
    let expensesImported: Int
    let categoriesCreated: Int
    let rowsSkipped: Int
    let duplicatesSkipped: Int
}

struct PendingExpense {
    let amount: Decimal
    let categoryId: UUID
    let categoryName: String
    let month: Int
    let year: Int
    let note: String
    let dateCreated: Date
}

struct DuplicateCandidate: Identifiable {
    let id = UUID()
    let pending: PendingExpense
    let matchingExpenses: [Expense]
    var include: Bool = false
}

struct CategoryMappingRow: View {
    let csvCategory: String
    @Binding var mapping: CategoryMapping
    let existingCategories: [Category]
    
    @State private var selectedOption: MappingOption = .createNew
    @State private var selectedExistingId: UUID?
    
    enum MappingOption: String, CaseIterable {
        case createNew = "Create new category"
        case mapToExisting = "Map to existing"
    }
    
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(csvCategory)
                    .font(.subheadline.weight(.medium))
                Text("from CSV")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(width: 120, alignment: .leading)
            
            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
            
            Picker("", selection: $selectedOption) {
                ForEach(MappingOption.allCases, id: \.self) { option in
                    Text(option.rawValue).tag(option)
                }
            }
            .labelsHidden()
            .frame(width: 160)
            .onChange(of: selectedOption) { _, newValue in
                updateMapping()
            }
            
            if selectedOption == .mapToExisting {
                Picker("", selection: $selectedExistingId) {
                    Text("Select...").tag(nil as UUID?)
                    ForEach(existingCategories) { category in
                        Text(category.name).tag(category.id as UUID?)
                    }
                }
                .labelsHidden()
                .frame(minWidth: 120)
                .onChange(of: selectedExistingId) { _, _ in
                    updateMapping()
                }
            } else {
                Text("Will create \"\(csvCategory)\"")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 120, alignment: .leading)
            }
            
            Spacer()
            
            mappingStatusIcon
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .onAppear {
            initializeFromMapping()
        }
    }
    
    private var mappingStatusIcon: some View {
        Group {
            switch mapping {
            case .existing:
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            case .createNew:
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(.blue)
            }
        }
    }
    
    private func initializeFromMapping() {
        switch mapping {
        case .existing(let id):
            selectedOption = .mapToExisting
            selectedExistingId = id
        case .createNew:
            selectedOption = .createNew
            selectedExistingId = nil
        }
    }
    
    private func updateMapping() {
        switch selectedOption {
        case .createNew:
            mapping = .createNew
        case .mapToExisting:
            if let id = selectedExistingId {
                mapping = .existing(id)
            } else if let firstCategory = existingCategories.first {
                selectedExistingId = firstCategory.id
                mapping = .existing(firstCategory.id)
            }
        }
    }
}

struct DuplicateReviewRow: View {
    @Binding var candidate: DuplicateCandidate
    let storeLookup: (UUID) -> String
    
    private var monthName: String {
        let symbols = Calendar.current.shortMonthSymbols
        let idx = candidate.pending.month - 1
        guard idx >= 0, idx < symbols.count else { return "?" }
        return symbols[idx]
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }
    
    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Toggle(isOn: $candidate.include) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("CSV: \(candidate.pending.categoryName)")
                                .font(.subheadline.weight(.medium))
                            Text("\(formatCurrency(candidate.pending.amount)) — \(monthName) \(candidate.pending.year)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if !candidate.pending.note.isEmpty {
                                Text(candidate.pending.note)
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .toggleStyle(.checkbox)
                
                Spacer()
                
                Text(candidate.include ? "Will import" : "Will skip")
                    .font(.caption)
                    .foregroundStyle(candidate.include ? .green : .orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(candidate.include ? Color.green.opacity(0.1) : Color.orange.opacity(0.1))
                    .clipShape(Capsule())
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("Existing match(es):")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                
                ForEach(candidate.matchingExpenses) { existing in
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.turn.down.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        
                        Text(storeLookup(existing.categoryId))
                            .font(.caption)
                        
                        Text(formatCurrency(existing.amount))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        
                        Text(formatDate(existing.dateCreated))
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                        
                        if !existing.note.isEmpty {
                            Text("— \(existing.note)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.leading, 24)
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(candidate.include ? Color.green.opacity(0.3) : Color.orange.opacity(0.3), lineWidth: 1)
        )
    }
}

#Preview {
    CSVImportView(store: BudgetStore())
}
