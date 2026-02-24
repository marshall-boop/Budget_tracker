//
//  AddExpenseView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI

struct ExpenseEntry: Identifiable {
    let id = UUID()
    var amountString: String = ""
    var month: Int
    var year: Int
    var note: String = ""
    
    var amount: Decimal? {
        Decimal(string: amountString)
    }
    
    var isValid: Bool {
        guard let amount = amount, amount != 0 else { return false }
        return true
    }
}

struct AddExpenseView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: BudgetStore
    
    var expenseToEdit: Expense?
    
    @State private var entries: [ExpenseEntry] = []
    @State private var selectedCategoryId: UUID?
    @State private var showingNewCategoryAlert = false
    @State private var newCategoryName = ""
    @State private var activeAmountFieldId: UUID?
    
    private var isEditing: Bool { expenseToEdit != nil }
    
    private var canSave: Bool {
        guard selectedCategoryId != nil else { return false }
        return entries.contains { $0.isValid }
    }
    
    private var validEntriesCount: Int {
        entries.filter { $0.isValid }.count
    }
    
    init(store: BudgetStore, expenseToEdit: Expense? = nil) {
        self.store = store
        self.expenseToEdit = expenseToEdit
        
        let calendar = Calendar.current
        let now = Date()
        let currentMonth = calendar.component(.month, from: now)
        let currentYear = calendar.component(.year, from: now)
        
        if let expense = expenseToEdit {
            let entry = ExpenseEntry(
                amountString: "\(expense.amount)",
                month: expense.month,
                year: expense.year,
                note: expense.note
            )
            _entries = State(initialValue: [entry])
            _selectedCategoryId = State(initialValue: expense.categoryId)
        } else {
            let entry = ExpenseEntry(month: currentMonth, year: currentYear)
            _entries = State(initialValue: [entry])
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            Form {
                categorySection
                
                ForEach(entries.indices, id: \.self) { index in
                    expenseEntrySection(index: index)
                }
                
                if !isEditing && selectedCategoryId != nil {
                    addAnotherSection
                }
            }
            .formStyle(.grouped)
        }
        .frame(minWidth: 450, minHeight: 500)
        .alert("New Category", isPresented: $showingNewCategoryAlert) {
            TextField("Category name", text: $newCategoryName)
            Button("Cancel", role: .cancel) {
                newCategoryName = ""
            }
            Button("Add") {
                if !newCategoryName.isEmpty {
                    store.addCategory(name: newCategoryName)
                    selectedCategoryId = store.categories.last?.id
                    newCategoryName = ""
                }
            }
        } message: {
            Text("Enter a name for the new category")
        }
    }
    
    private var header: some View {
        HStack {
            Button("Cancel") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            Spacer()
            
            VStack(spacing: 2) {
                Text(isEditing ? "Edit Expense" : "Add New Expense")
                    .font(.headline)
                
                if !isEditing && validEntriesCount > 1 {
                    Text("\(validEntriesCount) expenses")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            Button(isEditing ? "Save" : (validEntriesCount > 1 ? "Add All" : "Add")) {
                saveExpenses()
            }
            .keyboardShortcut(.defaultAction)
            .disabled(!canSave)
        }
        .padding()
        .background(Color(nsColor: .windowBackgroundColor))
    }
    
    private var categorySection: some View {
        Section("Category") {
            Picker("Category", selection: $selectedCategoryId) {
                Text("Select a category")
                    .tag(nil as UUID?)
                ForEach(store.categories) { category in
                    Text(category.name)
                        .tag(category.id as UUID?)
                }
            }
            .labelsHidden()
            .disabled(isEditing)
            
            Button {
                showingNewCategoryAlert = true
            } label: {
                Label("Add New Category", systemImage: "plus.circle")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.blue)
            .disabled(isEditing)
        }
    }
    
    private func expenseEntrySection(index: Int) -> some View {
        Section(entries.count > 1 ? "Expense \(index + 1)" : "Expense") {
            VStack(alignment: .leading, spacing: 12) {
                amountField(for: index)
                
                Divider()
                
                dateField(for: index)
                
                Divider()
                
                noteField(for: index)
                
                if entries.count > 1 && !isEditing {
                    Divider()
                    
                    HStack {
                        Spacer()
                        Button(role: .destructive) {
                            removeEntry(at: index)
                        } label: {
                            Label("Remove", systemImage: "trash")
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
    
    private func amountField(for index: Int) -> some View {
        HStack {
            Text("Amount")
                .foregroundStyle(.secondary)
            
            Spacer()
            
            HStack {
                Text("$")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                
                ZStack(alignment: .leading) {
                    if entries[index].amountString.isEmpty && activeAmountFieldId != entries[index].id {
                        Text("0.00")
                            .foregroundStyle(.secondary)
                            .font(.system(size: 18, weight: .medium, design: .rounded))
                    }
                    
                    TextField("", text: $entries[index].amountString, onEditingChanged: { editing in
                        activeAmountFieldId = editing ? entries[index].id : nil
                    })
                    .textFieldStyle(.plain)
                    .font(.system(size: 18, weight: .medium, design: .rounded))
                    .frame(width: 100)
                    .multilineTextAlignment(.trailing)
                }
            }
        }
    }
    
    private func dateField(for index: Int) -> some View {
        HStack {
            Text("Date")
                .foregroundStyle(.secondary)
            
            Spacer()
            
            Picker("Month", selection: $entries[index].month) {
                ForEach(1...12, id: \.self) { month in
                    Text(Calendar.current.monthSymbols[month - 1])
                        .tag(month)
                }
            }
            .labelsHidden()
            .frame(width: 120)
            
            Picker("Year", selection: $entries[index].year) {
                ForEach(yearRange, id: \.self) { year in
                    Text(String(year))
                        .tag(year)
                }
            }
            .labelsHidden()
            .frame(width: 80)
        }
    }
    
    private func noteField(for index: Int) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Note (Optional)")
                .foregroundStyle(.secondary)
            
            ZStack(alignment: .topLeading) {
                if entries[index].note.isEmpty {
                    Text("Add a note...")
                        .foregroundStyle(.tertiary)
                        .padding(.top, 8)
                        .padding(.leading, 4)
                }
                
                TextEditor(text: $entries[index].note)
                    .frame(minHeight: 40, maxHeight: 60)
                    .scrollContentBackground(.hidden)
            }
        }
    }
    
    private var addAnotherSection: some View {
        Section {
            Button {
                addAnotherExpense()
            } label: {
                Label("Add Another Expense", systemImage: "plus.circle.fill")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.blue)
        }
    }
    
    private var yearRange: [Int] {
        let currentYear = Calendar.current.component(.year, from: Date())
        return Array((currentYear - 10)...(currentYear + 1))
    }
    
    private func removeEntry(at index: Int) {
        withAnimation {
            _ = entries.remove(at: index)
        }
    }
    
    private func addAnotherExpense() {
        let calendar = Calendar.current
        let now = Date()
        let currentMonth = calendar.component(.month, from: now)
        let currentYear = calendar.component(.year, from: now)
        
        let newEntry = ExpenseEntry(month: currentMonth, year: currentYear)
        withAnimation {
            entries.append(newEntry)
        }
    }
    
    private func saveExpenses() {
        guard let categoryId = selectedCategoryId else { return }
        
        if let expense = expenseToEdit, let entry = entries.first, let amount = entry.amount {
            store.updateExpense(expense, amount: amount, categoryId: categoryId, month: entry.month, year: entry.year, note: entry.note)
        } else {
            for entry in entries where entry.isValid {
                if let amount = entry.amount {
                    store.addExpense(amount: amount, categoryId: categoryId, month: entry.month, year: entry.year, note: entry.note)
                }
            }
        }
        
        dismiss()
    }
}

#Preview {
    AddExpenseView(store: BudgetStore())
}
