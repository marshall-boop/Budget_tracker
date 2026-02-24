//
//  ContentView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI

enum AppTab: String, CaseIterable {
    case budget = "Budget"
    case analytics = "Analytics"
    case visualizations = "Visualizations"
    
    var icon: String {
        switch self {
        case .budget: return "dollarsign.circle"
        case .analytics: return "chart.line.uptrend.xyaxis"
        case .visualizations: return "chart.pie"
        }
    }
}

struct ContentView: View {
    @State var store: BudgetStore
    @State private var selectedTab: AppTab = .budget
    @State private var showingAddExpense = false
    @State private var showingCategoryManagement = false
    @State private var showingCSVImport = false
    @State private var showingDataManagement = false
    @State private var expenseToEdit: Expense?
    
    init(store: BudgetStore) {
        self.store = store
    }
    
    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailView
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showingAddExpense = true
                } label: {
                    Label("Add Expense", systemImage: "plus")
                }
                .help("Add New Expense")
                
                Button {
                    showingCSVImport = true
                } label: {
                    Label("Import CSV", systemImage: "square.and.arrow.down")
                }
                .help("Import Expenses from CSV")
                
                Button {
                    showingCategoryManagement = true
                } label: {
                    Label("Categories", systemImage: "tag")
                }
                .help("Manage Categories")
                
                Button {
                    showingDataManagement = true
                } label: {
                    Label("Data", systemImage: "externaldrive")
                }
                .help("Export & Import Data")
            }
        }
        .sheet(isPresented: $showingAddExpense) {
            AddExpenseView(store: store)
        }
        .sheet(item: $expenseToEdit) { expense in
            AddExpenseView(store: store, expenseToEdit: expense)
        }
        .sheet(isPresented: $showingCategoryManagement) {
            CategoryManagementView(store: store)
        }
        .sheet(isPresented: $showingCSVImport) {
            CSVImportView(store: store)
        }
        .sheet(isPresented: $showingDataManagement) {
            DataManagementView(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .addExpense)) { _ in
            showingAddExpense = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .importCSV)) { _ in
            showingCSVImport = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .dataManagement)) { _ in
            showingDataManagement = true
        }
    }
    
    private var sidebar: some View {
        List(selection: $selectedTab) {
            Section("Views") {
                ForEach(AppTab.allCases, id: \.self) { tab in
                    Label(tab.rawValue, systemImage: tab.icon)
                        .tag(tab)
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 180)
    }
    
    @ViewBuilder
    private var detailView: some View {
        switch selectedTab {
        case .budget:
            BudgetView(store: store, expenseToEdit: $expenseToEdit)
        case .analytics:
            AnalyticsView(store: store)
        case .visualizations:
            VisualizationView(store: store)
        }
    }
}

struct BudgetView: View {
    var store: BudgetStore
    @Binding var expenseToEdit: Expense?
    @State private var selectedYear: Int
    
    init(store: BudgetStore, expenseToEdit: Binding<Expense?>) {
        self.store = store
        self._expenseToEdit = expenseToEdit
        let currentYear = Calendar.current.component(.year, from: Date())
        _selectedYear = State(initialValue: currentYear)
    }
    
    var body: some View {
        HSplitView {
            yearSidebar
            
            ScrollView {
                LazyVStack(spacing: 20) {
                    yearHeader
                    
                    ForEach(1...12, id: \.self) { month in
                        MonthCard(
                            store: store,
                            month: month,
                            year: selectedYear,
                            onEditExpense: { expense in
                                expenseToEdit = expense
                            },
                            onDeleteExpense: { expense in
                                store.deleteExpense(expense)
                            }
                        )
                    }
                }
                .padding()
            }
            .frame(minWidth: 500)
        }
    }
    
    private var yearSidebar: some View {
        List(selection: $selectedYear) {
            Section("Years") {
                ForEach(store.availableYears, id: \.self) { year in
                    HStack {
                        Text(String(year))
                        Spacer()
                        Text(formatCurrency(store.totalForYear(year)))
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    }
                    .tag(year)
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 150, maxWidth: 200)
    }
    
    private var yearHeader: some View {
        VStack(spacing: 8) {
            Text(String(selectedYear))
                .font(.largeTitle.bold())
            
            Text("Total: \(formatCurrency(store.totalForYear(selectedYear)))")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
        .padding()
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }
}

struct MonthCard: View {
    let store: BudgetStore
    let month: Int
    let year: Int
    let onEditExpense: (Expense) -> Void
    let onDeleteExpense: (Expense) -> Void
    
    @State private var isExpanded = false
    
    private var expenses: [Expense] {
        store.expensesForMonth(month, year: year)
    }
    
    private var total: Decimal {
        store.totalForMonth(month, year: year)
    }
    
    private var monthName: String {
        Calendar.current.monthSymbols[month - 1]
    }
    
    private var categoryTotals: [(Category, Decimal)] {
        store.totalByCategory(for: month, year: year)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            monthHeader
            
            if !expenses.isEmpty {
                Divider()
                categoryBreakdown
                
                if isExpanded {
                    Divider()
                    expenseList
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
    
    private var monthHeader: some View {
        Button {
            if !expenses.isEmpty {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            }
        } label: {
            HStack {
                Text(monthName)
                    .font(.headline)
                
                Spacer()
                
                if expenses.isEmpty {
                    Text("No expenses")
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(expenses.count) expense(s)")
                        .foregroundStyle(.secondary)
                    
                    Text(formatCurrency(total))
                        .font(.headline)
                        .foregroundStyle(total > 0 ? .primary : .secondary)
                    
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private var categoryBreakdown: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(categoryTotals, id: \.0.id) { category, amount in
                HStack {
                    Circle()
                        .fill(colorForCategory(category))
                        .frame(width: 8, height: 8)
                    
                    Text(category.name)
                        .font(.subheadline)
                    
                    Spacer()
                    
                    Text(formatCurrency(amount))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }
    
    private var expenseList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(expenses.sorted(by: { $0.dateCreated > $1.dateCreated })) { expense in
                ExpenseRow(
                    expense: expense,
                    categoryName: store.category(for: expense.categoryId)?.name ?? "Unknown",
                    onEdit: { onEditExpense(expense) },
                    onDelete: { onDeleteExpense(expense) }
                )
                
                if expense.id != expenses.last?.id {
                    Divider()
                        .padding(.leading)
                }
            }
        }
    }
    
    private func colorForCategory(_ category: Category) -> Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan, .indigo, .mint, .teal, .yellow]
        let index = abs(category.name.hashValue) % colors.count
        return colors[index]
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }
}

struct ExpenseRow: View {
    let expense: Expense
    let categoryName: String
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    @State private var isHovering = false
    
    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: expense.dateCreated)
    }
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(categoryName)
                    .font(.subheadline.weight(.medium))
                
                if !expense.note.isEmpty {
                    Text(expense.note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                
                Text("Added \(formattedDate)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            
            Spacer()
            
            Text(formatCurrency(expense.amount))
                .font(.subheadline.weight(.medium))
            
            if isHovering {
                HStack(spacing: 8) {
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
                .transition(.opacity)
            }
        }
        .padding()
        .background(isHovering ? Color(nsColor: .controlBackgroundColor).opacity(0.5) : .clear)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }
}

#Preview {
    ContentView(store: BudgetStore())
}
