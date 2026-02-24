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
    
    enum ImportState {
        case selectFile
        case mapCategories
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
            
            Text("The CSV should have categories as column headers,\nwith month/year in the first column (e.g., \"January 2026\")")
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
        VStack(alignment: .leading, spacing: 8) {
            Text("Expected CSV Format:")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Month,Rent,Groceries,Utilities")
                Text("January 2026,1500,450.50,125")
                Text("2/2026,1500,,150")
            }
            .font(.system(size: 11, design: .monospaced))
            .foregroundStyle(.tertiary)
            
            Text("Date formats: \"January 2026\", \"Jan 2026\", \"1/2026\", or \"1-2026\"")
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
                errorMessage = "CSV must have at least two columns (Month and one category)"
                importState = .error
                return
            }
            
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
                        if !valueString.isEmpty, let amount = Decimal(string: valueString.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "")) {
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
            
        } catch {
            errorMessage = "Failed to read CSV file: \(error.localizedDescription)"
            importState = .error
        }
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
    
    private func performImport() {
        guard let csvData = csvData else { return }
        
        importState = .importing
        
        var categoryIdMap: [String: UUID] = [:]
        var categoriesCreated = 0
        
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
        
        var expensesImported = 0
        var rowsSkipped = 0
        
        for row in csvData.rows {
            for (categoryName, amount) in row.expenses {
                if let categoryId = categoryIdMap[categoryName] {
                    store.addExpense(amount: amount, categoryId: categoryId, month: row.month, year: row.year)
                    expensesImported += 1
                } else {
                    rowsSkipped += 1
                }
            }
        }
        
        let totalPossibleExpenses = csvData.rows.count * csvData.categories.count
        rowsSkipped = totalPossibleExpenses - expensesImported
        
        importSummary = ImportSummary(
            expensesImported: expensesImported,
            categoriesCreated: categoriesCreated,
            rowsSkipped: rowsSkipped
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
}

struct ImportSummary {
    let expensesImported: Int
    let categoriesCreated: Int
    let rowsSkipped: Int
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

#Preview {
    CSVImportView(store: BudgetStore())
}
