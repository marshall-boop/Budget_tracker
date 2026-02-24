//
//  DataManagementView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI
import UniformTypeIdentifiers
import AppKit

struct DataManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var store: BudgetStore
    
    @State private var showingExportSuccess = false
    @State private var showingImportSuccess = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @State private var importedCount = 0
    @State private var showingClearConfirmation = false
    @State private var replaceOnImport = false
    
    var body: some View {
        VStack(spacing: 0) {
            header
            
            ScrollView {
                VStack(spacing: 24) {
                    exportSection
                    importSection
                    dangerZone
                }
                .padding()
            }
        }
        .frame(minWidth: 500, minHeight: 450)
        .alert("Export Successful", isPresented: $showingExportSuccess) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("Your budget data has been exported successfully.")
        }
        .alert("Import Successful", isPresented: $showingImportSuccess) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("\(importedCount) expenses imported successfully.")
        }
        .alert("Error", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .alert("Clear All Data?", isPresented: $showingClearConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Clear All", role: .destructive) {
                store.clearAllData()
            }
        } message: {
            Text("This will permanently delete all categories and expenses. This action cannot be undone.")
        }
    }
    
    private var header: some View {
        HStack {
            Button("Done") {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
            
            Spacer()
            
            Text("Data Management")
                .font(.headline)
            
            Spacer()
            
            Button("") { }
                .hidden()
        }
        .padding()
        .background(Color(nsColor: .windowBackgroundColor))
    }
    
    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Export Data", systemImage: "square.and.arrow.up")
                .font(.headline)
            
            Text("Export all your categories and expenses to a CSV file for backup or transfer to another device.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(store.categories.count) categories")
                        .font(.subheadline)
                    Text("\(store.expenses.count) expenses")
                        .font(.subheadline)
                }
                .foregroundStyle(.secondary)
                
                Spacer()
                
                Button {
                    exportData()
                } label: {
                    Label("Export to CSV", systemImage: "arrow.down.doc")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var importSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Import Data", systemImage: "square.and.arrow.down")
                .font(.headline)
            
            Text("Restore data from a previously exported CSV backup file.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Toggle(isOn: $replaceOnImport) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Replace existing data")
                        .font(.subheadline)
                    Text("If enabled, all current data will be cleared before import")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.checkbox)
            
            HStack {
                Spacer()
                
                Button {
                    importData()
                } label: {
                    Label("Import from CSV", systemImage: "arrow.up.doc")
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var dangerZone: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label("Danger Zone", systemImage: "exclamationmark.triangle")
                .font(.headline)
                .foregroundStyle(.red)
            
            Text("Permanently delete all data from the app. This cannot be undone.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            HStack {
                Spacer()
                
                Button(role: .destructive) {
                    showingClearConfirmation = true
                } label: {
                    Label("Clear All Data", systemImage: "trash")
                }
            }
        }
        .padding()
        .background(Color.red.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func exportData() {
        let csvContent = store.exportToCSV()
        
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType.commaSeparatedText]
        panel.nameFieldStringValue = "budget_backup_\(formattedDate()).csv"
        panel.title = "Export Budget Data"
        panel.message = "Choose where to save your budget backup"
        
        panel.begin { response in
            if response == .OK, let url = panel.url {
                do {
                    try csvContent.write(to: url, atomically: true, encoding: .utf8)
                    showingExportSuccess = true
                } catch {
                    errorMessage = "Failed to save file: \(error.localizedDescription)"
                    showingError = true
                }
            }
        }
    }
    
    private func importData() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType.commaSeparatedText, UTType(filenameExtension: "csv")!]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Import Budget Data"
        panel.message = "Select a budget backup CSV file"
        
        panel.begin { response in
            if response == .OK, let url = panel.url {
                do {
                    let content = try String(contentsOf: url, encoding: .utf8)
                    let previousCount = store.expenses.count
                    try store.importFromCSV(content, replaceExisting: replaceOnImport)
                    importedCount = store.expenses.count - (replaceOnImport ? 0 : previousCount)
                    showingImportSuccess = true
                } catch {
                    errorMessage = error.localizedDescription
                    showingError = true
                }
            }
        }
    }
    
    private func formattedDate() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: Date())
    }
}

#Preview {
    DataManagementView(store: BudgetStore())
}
