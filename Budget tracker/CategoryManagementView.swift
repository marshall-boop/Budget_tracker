//
//  CategoryManagementView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI

struct CategoryManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: BudgetStore
    
    @State private var showingAddCategory = false
    @State private var newCategoryName = ""
    @State private var editingCategory: Category?
    @State private var editedName = ""
    @State private var categoryToDelete: Category?
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            List {
                ForEach(store.categories) { category in
                    CategoryRow(
                        category: category,
                        expenseCount: expenseCount(for: category),
                        onEdit: {
                            editingCategory = category
                            editedName = category.name
                        },
                        onDelete: {
                            categoryToDelete = category
                        }
                    )
                }
            }
            .listStyle(.inset)
        }
        .frame(minWidth: 350, minHeight: 400)
        .alert("New Category", isPresented: $showingAddCategory) {
            TextField("Category name", text: $newCategoryName)
            Button("Cancel", role: .cancel) {
                newCategoryName = ""
            }
            Button("Add") {
                if !newCategoryName.isEmpty {
                    store.addCategory(name: newCategoryName)
                    newCategoryName = ""
                }
            }
        } message: {
            Text("Enter a name for the new category")
        }
        .alert("Edit Category", isPresented: .init(
            get: { editingCategory != nil },
            set: { if !$0 { editingCategory = nil } }
        )) {
            TextField("Category name", text: $editedName)
            Button("Cancel", role: .cancel) {
                editingCategory = nil
                editedName = ""
            }
            Button("Save") {
                if let category = editingCategory, !editedName.isEmpty {
                    store.updateCategory(category, newName: editedName)
                }
                editingCategory = nil
                editedName = ""
            }
        } message: {
            Text("Enter a new name for the category")
        }
        .alert("Delete Category?", isPresented: .init(
            get: { categoryToDelete != nil },
            set: { if !$0 { categoryToDelete = nil } }
        )) {
            Button("Cancel", role: .cancel) {
                categoryToDelete = nil
            }
            Button("Delete", role: .destructive) {
                if let category = categoryToDelete {
                    store.deleteCategory(category)
                }
                categoryToDelete = nil
            }
        } message: {
            if let category = categoryToDelete {
                let count = expenseCount(for: category)
                if count > 0 {
                    Text("This will also delete \(count) expense(s) in this category.")
                } else {
                    Text("Are you sure you want to delete \"\(category.name)\"?")
                }
            }
        }
    }
    
    private var header: some View {
        HStack {
            Button("Done") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            Spacer()
            
            Text("Manage Categories")
                .font(.headline)
            
            Spacer()
            
            Button {
                showingAddCategory = true
            } label: {
                Image(systemName: "plus")
            }
        }
        .padding()
        .background(Color(nsColor: .windowBackgroundColor))
    }
    
    private func expenseCount(for category: Category) -> Int {
        store.expenses.filter { $0.categoryId == category.id }.count
    }
}

struct CategoryRow: View {
    let category: Category
    let expenseCount: Int
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(category.name)
                    .font(.body)
                Text("\(expenseCount) expense(s)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button {
                onEdit()
            } label: {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            
            Button {
                onDelete()
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(.red)
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    CategoryManagementView(store: BudgetStore())
}
