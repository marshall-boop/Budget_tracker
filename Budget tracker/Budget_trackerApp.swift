//
//  Budget_trackerApp.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI

@main
struct Budget_trackerApp: App {
    @State private var store = BudgetStore()
    
    var body: some Scene {
        WindowGroup {
            ContentView(store: store)
        }
        .windowStyle(.automatic)
        .defaultSize(width: 900, height: 700)
        .commands {
            CommandGroup(after: .newItem) {
                Button("Add Expense") {
                    NotificationCenter.default.post(name: .addExpense, object: nil)
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
                
                Divider()
                
                Button("Import from CSV...") {
                    NotificationCenter.default.post(name: .importCSV, object: nil)
                }
                .keyboardShortcut("i", modifiers: [.command, .shift])
                
                Button("Export & Backup...") {
                    NotificationCenter.default.post(name: .dataManagement, object: nil)
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }
        }
        
        Window("Import Expenses from CSV", id: WindowID.csvImport) {
            CSVImportView(store: store)
        }
        .defaultSize(width: 660, height: 560)
        .windowResizability(.contentMinSize)
    }
}

enum WindowID {
    static let csvImport = "csv-import"
}

extension Notification.Name {
    static let addExpense = Notification.Name("addExpense")
    static let importCSV = Notification.Name("importCSV")
    static let dataManagement = Notification.Name("dataManagement")
}
