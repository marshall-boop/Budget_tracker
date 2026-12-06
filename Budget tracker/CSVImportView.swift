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
    
    @State private var rawHeaders: [String] = []
    @State private var rawRows: [[String]] = []
    @State private var colDate: Int?
    @State private var colAmount: Int?
    @State private var colNote: Int?
    @State private var colCategory: Int?
    @State private var colType: Int?
    @State private var invertAmounts: Bool = true
    @State private var detectedSourceName: String?
    
    @State private var editableTransactions: [EditableTransaction] = []
    @State private var pendingNewCategories: [String] = []
    @State private var showIgnoredRows: Bool = false
    @State private var newCategoryRowId: UUID?
    @State private var newCategoryName: String = ""
    
    enum ImportState {
        case selectFile
        case mapColumns
        case editRows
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
            case .mapColumns:
                mapColumnsView
            case .editRows:
                editRowsView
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
        .frame(
            minWidth: isWideState ? 780 : 520,
            idealWidth: isWideState ? 980 : 620,
            maxWidth: .infinity,
            minHeight: isWideState ? 480 : 430,
            idealHeight: isWideState ? 680 : 560,
            maxHeight: .infinity
        )
        .sheet(isPresented: Binding(get: { newCategoryRowId != nil }, set: { if !$0 { newCategoryRowId = nil } })) {
            newCategorySheet
        }
        .onDisappear {
            resetImportSession()
        }
        .onAppear {
            if importState != .selectFile {
                resetImportSession()
            }
        }
    }
    
    private var isWideState: Bool {
        importState == .editRows || importState == .mapColumns
    }
    
    private var canStartOver: Bool {
        switch importState {
        case .mapColumns, .editRows, .mapCategories, .reviewDuplicates, .error:
            return true
        case .selectFile, .importing, .complete:
            return false
        }
    }
    
    private func resetImportSession() {
        importState = .selectFile
        csvData = nil
        categoryMappings = [:]
        errorMessage = nil
        importSummary = nil
        duplicateCandidates = []
        nonDuplicateRows = []
        rawHeaders = []
        rawRows = []
        colDate = nil
        colAmount = nil
        colNote = nil
        colCategory = nil
        colType = nil
        invertAmounts = true
        detectedSourceName = nil
        editableTransactions = []
        pendingNewCategories = []
        showIgnoredRows = false
        newCategoryRowId = nil
        newCategoryName = ""
    }
    
    private var header: some View {
        HStack {
            Button(importState == .complete ? "Close" : "Cancel") {
                resetImportSession()
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            if canStartOver {
                Button("Choose Different File") {
                    resetImportSession()
                    selectFile()
                }
            }
            
            Spacer()
            
            if importState == .mapColumns {
                Button("Continue") {
                    buildEditableTransactions()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(colDate == nil || colAmount == nil)
            } else if importState == .editRows {
                Button("Import \(includedRowCount) Expenses") {
                    importEditedRows()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canImportEditedRows)
            } else if importState == .mapCategories {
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
                    resetImportSession()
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
    
    private var mapColumnsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("This CSV doesn't match a known format")
                    .font(.headline)
                Text("Tell us which columns to use. Everything else will be ignored.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top)
            
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 12) {
                GridRow {
                    Text("Date")
                        .font(.subheadline.weight(.medium))
                    columnPicker(selection: $colDate, allowNone: false)
                }
                GridRow {
                    Text("Amount")
                        .font(.subheadline.weight(.medium))
                    columnPicker(selection: $colAmount, allowNone: false)
                }
                GridRow {
                    Text("Note")
                        .font(.subheadline.weight(.medium))
                    columnPicker(selection: $colNote, allowNone: true)
                }
                GridRow {
                    Text("Category hint")
                        .font(.subheadline.weight(.medium))
                    columnPicker(selection: $colCategory, allowNone: true)
                }
            }
            
            Toggle(isOn: $invertAmounts) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Flip the sign of amounts")
                    Text("Turn this on when spending is written as a negative number, as most banks do.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.checkbox)
            
            Divider()
            
            Text("First rows of your file")
                .font(.subheadline.weight(.medium))
            
            ScrollView([.horizontal, .vertical]) {
                Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                    GridRow {
                        ForEach(rawHeaders.indices, id: \.self) { index in
                            Text(rawHeaders[index])
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(roleLabel(for: index) == nil ? .secondary : .primary)
                        }
                    }
                    GridRow {
                        ForEach(rawHeaders.indices, id: \.self) { index in
                            Text(roleLabel(for: index) ?? "ignored")
                                .font(.caption2)
                                .foregroundStyle(roleLabel(for: index) == nil ? Color.secondary.opacity(0.6) : Color.blue)
                        }
                    }
                    ForEach(rawRows.prefix(5).indices, id: \.self) { rowIndex in
                        GridRow {
                            ForEach(rawHeaders.indices, id: \.self) { colIndex in
                                Text(colIndex < rawRows[rowIndex].count ? rawRows[rowIndex][colIndex] : "")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
                .padding(8)
            }
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            
            Spacer()
        }
        .padding()
    }
    
    private func columnPicker(selection: Binding<Int?>, allowNone: Bool) -> some View {
        Picker("", selection: selection) {
            if allowNone {
                Text("None").tag(nil as Int?)
            }
            ForEach(rawHeaders.indices, id: \.self) { index in
                Text(rawHeaders[index].isEmpty ? "Column \(index + 1)" : rawHeaders[index])
                    .tag(index as Int?)
            }
        }
        .labelsHidden()
        .frame(width: 220)
    }
    
    private func roleLabel(for index: Int) -> String? {
        if index == colDate { return "Date" }
        if index == colAmount { return "Amount" }
        if index == colNote { return "Note" }
        if index == colCategory { return "Category hint" }
        return nil
    }
    
    private var editRowsView: some View {
        VStack(spacing: 0) {
            editRowsToolbar
            
            Divider()
            
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach($editableTransactions) { $transaction in
                        if showIgnoredRows || transaction.autoExcludeReason == nil {
                            EditableTransactionRow(
                                transaction: $transaction,
                                existingCategories: store.sortedCategories,
                                pendingNewCategories: pendingNewCategories,
                                onRequestNewCategory: {
                                    newCategoryName = transaction.sourceCategory
                                    newCategoryRowId = transaction.id
                                },
                                onApplyToMatchingSource: { choice in
                                    applyChoiceToMatchingSource(choice, source: transaction.sourceCategory)
                                }
                            )
                        }
                    }
                }
                .padding()
            }
            
            Divider()
            
            editRowsFooter
        }
    }
    
    private var editRowsToolbar: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    if let source = detectedSourceName {
                        Text("\(source) statement detected")
                            .font(.subheadline.weight(.semibold))
                    } else {
                        Text("Review and edit before importing")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text("Assign a category to each expense. Edit dates, amounts, and notes as needed.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Button("Change columns") {
                    importState = .mapColumns
                }
                .font(.caption)
            }
            
            HStack(spacing: 12) {
                Button("Use CSV categories for unassigned") {
                    autoAssignFromSourceCategories()
                }
                .font(.caption)
                .disabled(!editableTransactions.contains { $0.include && $0.categoryChoice == .unassigned && !$0.sourceCategory.isEmpty })
                
                if ignoredRowCount > 0 {
                    Divider().frame(height: 14)
                    
                    Toggle(isOn: $showIgnoredRows) {
                        Text("Show \(ignoredRowCount) ignored row(s)")
                            .font(.caption)
                    }
                    .toggleStyle(.checkbox)
                }
                
                Spacer()
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    private var editRowsFooter: some View {
        HStack {
            if unassignedCount > 0 {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.caption)
                Text("\(unassignedCount) expense(s) still need a category")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.caption)
                Text("Ready to import")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Text("\(includedRowCount) of \(editableTransactions.count) row(s) selected")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
    }
    
    private var newCategorySheet: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Category")
                .font(.headline)
            
            TextField("Category name", text: $newCategoryName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 260)
            
            HStack {
                Spacer()
                
                Button("Cancel") {
                    newCategoryRowId = nil
                }
                .keyboardShortcut(.cancelAction)
                
                Button("Create") {
                    confirmNewCategory()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(newCategoryName.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding()
    }
    
    private var ignoredRowCount: Int {
        editableTransactions.filter { $0.autoExcludeReason != nil }.count
    }
    
    private var includedRowCount: Int {
        editableTransactions.filter { $0.include }.count
    }
    
    private var unassignedCount: Int {
        editableTransactions.filter { $0.include && $0.categoryChoice == .unassigned }.count
    }
    
    private var canImportEditedRows: Bool {
        includedRowCount > 0 && unassignedCount == 0
    }
    
    private func confirmNewCategory() {
        let name = newCategoryName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let rowId = newCategoryRowId else { return }
        
        let choice: RowCategoryChoice
        if let existing = store.categories.first(where: { $0.name.lowercased() == name.lowercased() }) {
            choice = .existing(existing.id)
        } else {
            if !pendingNewCategories.contains(where: { $0.lowercased() == name.lowercased() }) {
                pendingNewCategories.append(name)
            }
            choice = .createNew(name)
        }
        
        if let index = editableTransactions.firstIndex(where: { $0.id == rowId }) {
            editableTransactions[index].categoryChoice = choice
        }
        
        newCategoryRowId = nil
        newCategoryName = ""
    }
    
    private func applyChoiceToMatchingSource(_ choice: RowCategoryChoice, source: String) {
        guard !source.isEmpty else { return }
        for index in editableTransactions.indices where editableTransactions[index].sourceCategory == source {
            editableTransactions[index].categoryChoice = choice
        }
    }
    
    private func autoAssignFromSourceCategories() {
        for index in editableTransactions.indices {
            guard editableTransactions[index].include,
                  editableTransactions[index].categoryChoice == .unassigned else { continue }
            
            let source = editableTransactions[index].sourceCategory
            guard !source.isEmpty else { continue }
            
            if let existing = store.categories.first(where: { $0.name.lowercased() == source.lowercased() }) {
                editableTransactions[index].categoryChoice = .existing(existing.id)
            } else {
                if !pendingNewCategories.contains(where: { $0.lowercased() == source.lowercased() }) {
                    pendingNewCategories.append(source)
                }
                editableTransactions[index].categoryChoice = .createNew(source)
            }
        }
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
                                existingCategories: store.sortedCategories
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
                        Text("\(summary.rowsSkipped) row(s) skipped")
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
                resetImportSession()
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
            
            switch detectFormat(headers: headers, lines: lines) {
            case .transactionRows:
                parseTransactionCSV(headers: headers, lines: lines)
            case .categoryColumns:
                parseCategoryColumnsCSV(headers: headers, lines: lines)
            case .needsMapping:
                prepareColumnMapping(headers: headers, lines: lines)
            }
            
        } catch {
            errorMessage = "Failed to read CSV file: \(error.localizedDescription)"
            importState = .error
        }
    }
    
    private enum DetectedFormat {
        case transactionRows
        case categoryColumns
        case needsMapping
    }
    
    private func detectFormat(headers: [String], lines: [String]) -> DetectedFormat {
        if isTransactionFormat(headers: headers) {
            return .transactionRows
        }
        
        // Format 2 requires the first cell of the first data row to read as a month/year.
        if lines.count > 1,
           let firstCell = parseCSVLine(lines[1]).first,
           parseMonthYear(firstCell) != nil {
            return .categoryColumns
        }
        
        return .needsMapping
    }
    
    /// Matches the documented "Date,Category,Amount[,Note]" layout only. Wider exports such as
    /// bank statements fall through to the column-mapping editor instead of being guessed at.
    private func isTransactionFormat(headers: [String]) -> Bool {
        guard headers.count == 3 || headers.count == 4 else { return false }
        let normalizedHeaders = headers.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        let dateKeywords = ["date", "transaction date", "trans date", "transaction_date"]
        let categoryKeywords = ["category", "type", "description", "cat"]
        let amountKeywords = ["amount", "total", "cost", "price", "value"]
        
        guard let dateCol = normalizedHeaders.firstIndex(where: { header in dateKeywords.contains(where: { header.contains($0) }) }),
              let catCol = normalizedHeaders.firstIndex(where: { header in categoryKeywords.contains(where: { header.contains($0) }) }),
              let amtCol = normalizedHeaders.firstIndex(where: { header in amountKeywords.contains(where: { header.contains($0) }) }) else {
            return false
        }
        
        return Set([dateCol, catCol, amtCol]).count == 3
    }
    
    private func isChaseFormat(headers: [String]) -> Bool {
        let normalized = Set(headers.map { $0.lowercased().trimmingCharacters(in: .whitespaces) })
        return normalized.contains("transaction date")
            && normalized.contains("post date")
            && normalized.contains("description")
            && normalized.contains("amount")
    }
    
    private static let cardPaymentPatterns = [
        "automatic payment - thank",
        "automatic payment thank",
        "online payment - thank",
        "payment thank you",
        "autopay payment"
    ]
    
    private func cardPaymentReason(description: String, type: String) -> String? {
        let desc = description.lowercased()
        if Self.cardPaymentPatterns.contains(where: { desc.contains($0) }) {
            return "Card payment"
        }
        if type.lowercased() == "payment" {
            return "Card payment"
        }
        return nil
    }
    
    private func prepareColumnMapping(headers: [String], lines: [String]) {
        rawHeaders = headers
        rawRows = lines.dropFirst().map { parseCSVLine($0) }
        
        let normalized = headers.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        
        if isChaseFormat(headers: headers) {
            detectedSourceName = "Chase"
            // Chase pre-adjustments: keep Transaction Date / Amount / Category, move
            // Description into the note, and drop Post Date, Type and Memo.
            colDate = normalized.firstIndex(of: "transaction date")
            colAmount = normalized.firstIndex(of: "amount")
            colNote = normalized.firstIndex(of: "description")
            colCategory = normalized.firstIndex(of: "category")
            colType = normalized.firstIndex(of: "type")
            invertAmounts = true
            buildEditableTransactions()
            return
        }
        
        detectedSourceName = nil
        colType = nil
        colDate = normalized.firstIndex { $0.contains("date") }
        colAmount = normalized.firstIndex { header in
            ["amount", "total", "cost", "price", "value", "debit"].contains(where: { header.contains($0) })
        }
        colNote = normalized.firstIndex { header in
            ["description", "note", "memo", "payee", "merchant", "comment"].contains(where: { header.contains($0) })
        }
        colCategory = normalized.firstIndex { $0.contains("category") }
        invertAmounts = false
        
        importState = .mapColumns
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
    
    private func buildEditableTransactions() {
        guard let dateCol = colDate, let amountCol = colAmount else { return }
        
        var transactions: [EditableTransaction] = []
        
        for values in rawRows {
            guard dateCol < values.count, amountCol < values.count else { continue }
            
            let dateString = values[dateCol].trimmingCharacters(in: .whitespaces)
            let rawAmount = values[amountCol].trimmingCharacters(in: .whitespaces)
            guard !dateString.isEmpty, !rawAmount.isEmpty else { continue }
            
            let note = colNote.flatMap { $0 < values.count ? values[$0].trimmingCharacters(in: .whitespaces) : nil } ?? ""
            let sourceCategory = colCategory.flatMap { $0 < values.count ? values[$0].trimmingCharacters(in: .whitespaces) : nil } ?? ""
            let typeValue = colType.flatMap { $0 < values.count ? values[$0].trimmingCharacters(in: .whitespaces) : nil } ?? ""
            
            let cleanedAmount = rawAmount
                .replacingOccurrences(of: "$", with: "")
                .replacingOccurrences(of: ",", with: "")
            
            let displayAmount: String
            if invertAmounts, let parsed = Decimal(string: cleanedAmount) {
                displayAmount = "\(-parsed)"
            } else {
                displayAmount = cleanedAmount
            }
            
            let reason = cardPaymentReason(description: note, type: typeValue)
            
            var choice: RowCategoryChoice = .unassigned
            if let ruleCategory = Self.keywordCategoryRules.first(where: { rule in
                rule.keywords.contains { note.lowercased().contains($0) }
            })?.category {
                choice = categoryChoice(named: ruleCategory)
            } else if !sourceCategory.isEmpty,
               let existing = store.categories.first(where: { $0.name.lowercased() == sourceCategory.lowercased() }) {
                choice = .existing(existing.id)
            }
            
            transactions.append(EditableTransaction(
                include: reason == nil,
                dateString: dateString,
                amountString: displayAmount,
                note: note,
                sourceCategory: sourceCategory,
                categoryChoice: choice,
                autoExcludeReason: reason
            ))
        }
        
        editableTransactions = transactions
        importState = .editRows
    }
    
    private static let keywordCategoryRules: [(keywords: [String], category: String)] = [
        (["grubhub"], "Eating out"),
        (["tesla", "evgo", "clipper"], "Transportation")
    ]
    
    private func categoryChoice(named name: String) -> RowCategoryChoice {
        if let existing = store.categories.first(where: { $0.name.lowercased() == name.lowercased() }) {
            return .existing(existing.id)
        }
        if !pendingNewCategories.contains(where: { $0.lowercased() == name.lowercased() }) {
            pendingNewCategories.append(name)
        }
        return .createNew(name)
    }
    
    private func importEditedRows() {
        var categoriesCreated = 0
        var createdIds: [String: UUID] = [:]
        
        for name in pendingNewCategories {
            let isUsed = editableTransactions.contains { $0.include && $0.categoryChoice == .createNew(name) }
            guard isUsed else { continue }
            
            if let existing = store.categories.first(where: { $0.name.lowercased() == name.lowercased() }) {
                createdIds[name] = existing.id
            } else {
                store.addCategory(name: name)
                if let newCategory = store.categories.last {
                    createdIds[name] = newCategory.id
                    categoriesCreated += 1
                }
            }
        }
        
        var pendings: [PendingExpense] = []
        var rowsSkipped = 0
        
        for transaction in editableTransactions {
            guard transaction.include else {
                rowsSkipped += 1
                continue
            }
            
            guard let (month, year) = parseTransactionDate(transaction.dateString),
                  let amount = Decimal(string: transaction.amountString.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: ",", with: "")) else {
                rowsSkipped += 1
                continue
            }
            
            let categoryId: UUID
            let categoryName: String
            switch transaction.categoryChoice {
            case .existing(let id):
                guard let category = store.category(for: id) else {
                    rowsSkipped += 1
                    continue
                }
                categoryId = id
                categoryName = category.name
            case .createNew(let name):
                guard let id = createdIds[name] else {
                    rowsSkipped += 1
                    continue
                }
                categoryId = id
                categoryName = name
            case .unassigned:
                rowsSkipped += 1
                continue
            }
            
            let explicitDate = parseFullDate(transaction.dateString)
            pendings.append(PendingExpense(
                amount: amount,
                categoryId: categoryId,
                categoryName: categoryName,
                month: month,
                year: year,
                note: transaction.note,
                dateCreated: explicitDate ?? Date(),
                hasExplicitDate: explicitDate != nil
            ))
        }
        
        processPendingExpenses(pendings, categoriesCreated: categoriesCreated, rowsSkipped: rowsSkipped)
    }
    
    private func performImport() {
        guard let csvData = csvData else { return }
        
        let result = buildCategoryIdMap()
        let categoryIdMap = result.map
        let categoriesCreated = result.created
        
        var pendings: [PendingExpense] = []
        var rowsSkipped = 0
        
        for row in csvData.rows {
            for (categoryName, amount) in row.expenses {
                guard let categoryId = categoryIdMap[categoryName] else {
                    rowsSkipped += 1
                    continue
                }
                
                let explicitDate = row.dates[categoryName]
                pendings.append(PendingExpense(
                    amount: amount, categoryId: categoryId, categoryName: categoryName,
                    month: row.month, year: row.year,
                    note: row.notes[categoryName] ?? "",
                    dateCreated: explicitDate ?? Date(),
                    hasExplicitDate: explicitDate != nil
                ))
            }
        }
        
        processPendingExpenses(pendings, categoriesCreated: categoriesCreated, rowsSkipped: rowsSkipped)
    }
    
    private func processPendingExpenses(_ pendings: [PendingExpense], categoriesCreated: Int, rowsSkipped: Int) {
        var pendingDuplicates: [DuplicateCandidate] = []
        var safePending: [PendingExpense] = []
        
        let calendar = Calendar.current
        
        for pending in pendings {
            let matches = store.expensesForMonth(pending.month, year: pending.year).filter { existing in
                guard existing.categoryId == pending.categoryId else { return false }
                guard existing.amount == pending.amount else { return false }
                guard pending.hasExplicitDate else { return true }
                return calendar.isDate(existing.dateCreated, inSameDayAs: pending.dateCreated)
            }
            
            if matches.isEmpty {
                safePending.append(pending)
            } else {
                pendingDuplicates.append(DuplicateCandidate(pending: pending, matchingExpenses: matches))
            }
        }
        
        if pendingDuplicates.isEmpty {
            importState = .importing
            for p in safePending {
                store.addExpense(amount: p.amount, categoryId: p.categoryId, month: p.month, year: p.year, note: p.note, dateCreated: p.dateCreated)
            }
            importSummary = ImportSummary(
                expensesImported: safePending.count, categoriesCreated: categoriesCreated,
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
    /// True when a specific day came from the CSV rather than defaulting to "now". Month-column
    /// files carry no day, so duplicate matching falls back to the month for those.
    var hasExplicitDate: Bool = false
}

struct DuplicateCandidate: Identifiable {
    let id = UUID()
    let pending: PendingExpense
    let matchingExpenses: [Expense]
    var include: Bool = false
}

enum RowCategoryChoice: Hashable {
    case unassigned
    case existing(UUID)
    case createNew(String)
}

struct EditableTransaction: Identifiable {
    let id = UUID()
    var include: Bool
    var dateString: String
    var amountString: String
    var note: String
    var sourceCategory: String
    var categoryChoice: RowCategoryChoice
    var autoExcludeReason: String?
}

struct EditableTransactionRow: View {
    @Binding var transaction: EditableTransaction
    let existingCategories: [Category]
    let pendingNewCategories: [String]
    let onRequestNewCategory: () -> Void
    let onApplyToMatchingSource: (RowCategoryChoice) -> Void
    
    private var categoryLabel: String {
        switch transaction.categoryChoice {
        case .unassigned:
            return "Choose category"
        case .existing(let id):
            return existingCategories.first { $0.id == id }?.name ?? "Unknown"
        case .createNew(let name):
            return "\(name) (new)"
        }
    }
    
    private var isUnassigned: Bool {
        transaction.categoryChoice == .unassigned
    }
    
    var body: some View {
        HStack(spacing: 10) {
            Toggle("", isOn: $transaction.include)
                .toggleStyle(.checkbox)
                .labelsHidden()
            
            TextField("Date", text: $transaction.dateString)
                .textFieldStyle(.roundedBorder)
                .frame(width: 92)
            
            TextField("Amount", text: $transaction.amountString)
                .textFieldStyle(.roundedBorder)
                .frame(width: 80)
                .multilineTextAlignment(.trailing)
            
            TextField("Note", text: $transaction.note)
                .textFieldStyle(.roundedBorder)
                .frame(minWidth: 180)
            
            Menu {
                ForEach(existingCategories) { category in
                    Button(category.name) {
                        transaction.categoryChoice = .existing(category.id)
                    }
                }
                
                if !pendingNewCategories.isEmpty {
                    Divider()
                    ForEach(pendingNewCategories.sorted { $0.localizedStandardCompare($1) == .orderedAscending }, id: \.self) { name in
                        Button("\(name) (new)") {
                            transaction.categoryChoice = .createNew(name)
                        }
                    }
                }
                
                Divider()
                
                Button("New Category…") {
                    onRequestNewCategory()
                }
                
                if !transaction.sourceCategory.isEmpty && !isUnassigned {
                    Divider()
                    Button("Apply to all \"\(transaction.sourceCategory)\" rows") {
                        onApplyToMatchingSource(transaction.categoryChoice)
                    }
                }
            } label: {
                Text(categoryLabel)
                    .lineLimit(1)
                    .foregroundStyle(isUnassigned ? Color.orange : Color.primary)
            }
            .frame(width: 170)
            
            if let reason = transaction.autoExcludeReason {
                Text(reason)
                    .font(.caption2)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.12))
                    .clipShape(Capsule())
            } else if !transaction.sourceCategory.isEmpty {
                Text(transaction.sourceCategory)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .frame(width: 110, alignment: .leading)
            } else {
                Spacer().frame(width: 110)
            }
        }
        .opacity(transaction.include ? 1 : 0.45)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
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
                            Text("\(formatCurrency(candidate.pending.amount)) — \(candidate.pending.hasExplicitDate ? formatDate(candidate.pending.dateCreated) : "\(monthName) \(candidate.pending.year)")")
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
