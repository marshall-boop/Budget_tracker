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
    case investing = "Investing"
    
    var icon: String {
        switch self {
        case .budget: return "dollarsign.circle"
        case .analytics: return "chart.line.uptrend.xyaxis"
        case .visualizations: return "chart.pie"
        case .investing: return "chart.line.uptrend.xyaxis.circle"
        }
    }
}

struct ContentView: View {
    @Environment(\.openWindow) private var openWindow
    @State var store: BudgetStore
    @State private var selectedTab: AppTab = .budget
    @State private var showingAddExpense = false
    @State private var showingCategoryManagement = false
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
                    openWindow(id: WindowID.csvImport)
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
        .sheet(isPresented: $showingDataManagement) {
            DataManagementView(store: store)
        }
        .onReceive(NotificationCenter.default.publisher(for: .addExpense)) { _ in
            showingAddExpense = true
        }
        .onReceive(NotificationCenter.default.publisher(for: .importCSV)) { _ in
            openWindow(id: WindowID.csvImport)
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
        case .investing:
            InvestingView(store: store)
        }
    }
}

struct BudgetView: View {
    var store: BudgetStore
    @Binding var expenseToEdit: Expense?
    @State private var selectedYear: Int
    @State private var expandedMonths: Set<Int> = []
    @State private var searchText = ""
    @State private var isSearching = false
    @State private var currentMatchIndex = 0
    @State private var activeMatchId: UUID?
    @State private var expenseDisplayMode: ExpenseDisplayMode = .chronological
    @State private var showSalarySheet = false
    @State private var salarySheetYear: Int = 2026
    @State private var salaryInput: String = ""
    @AppStorage("collapsedCompletedMonths") private var collapsedMonthsStorage: String = ""
    @FocusState private var isSearchFieldFocused: Bool
    
    enum ExpenseDisplayMode: String, CaseIterable {
        case chronological = "Chronological"
        case byCategory = "By Category"
    }
    
    init(store: BudgetStore, expenseToEdit: Binding<Expense?>) {
        self.store = store
        self._expenseToEdit = expenseToEdit
        let currentYear = Calendar.current.component(.year, from: Date())
        _selectedYear = State(initialValue: currentYear)
    }
    
    private func matchesSearch(_ expense: Expense, query: String) -> Bool {
        let amountStr = formatCurrency(expense.amount).lowercased()
        let rawAmount = "\(expense.amount)"
        if amountStr.contains(query) || rawAmount.contains(query) { return true }
        if expense.note.lowercased().contains(query) { return true }
        return false
    }
    
    private var searchMatches: [Expense] {
        guard !searchText.isEmpty else { return [] }
        let query = searchText.lowercased()
        var results: [Expense] = []
        for month in (1...12) where expandedMonths.contains(month) && !isCollapsed(month) {
            let expenses = store.expensesForMonth(month, year: selectedYear)
                .sorted { $0.dateCreated > $1.dateCreated }
            results.append(contentsOf: expenses.filter { matchesSearch($0, query: query) })
        }
        return results
    }
    
    private var collapsedMonthKeys: Set<String> {
        Set(collapsedMonthsStorage.split(separator: ",").map(String.init))
    }
    
    private func collapseKey(_ month: Int) -> String {
        "\(selectedYear)-\(month)"
    }
    
    private func isCollapsed(_ month: Int) -> Bool {
        collapsedMonthKeys.contains(collapseKey(month))
            && store.allInstitutionsCompleted(month: month, year: selectedYear)
    }
    
    private func toggleCollapsed(_ month: Int) {
        var keys = collapsedMonthKeys
        let key = collapseKey(month)
        if keys.contains(key) {
            keys.remove(key)
        } else {
            keys.insert(key)
        }
        collapsedMonthsStorage = keys.sorted().joined(separator: ",")
    }
    
    private func navigateMatch(forward: Bool) {
        let matches = searchMatches
        guard !matches.isEmpty else { return }
        if forward {
            currentMatchIndex = (currentMatchIndex + 1) % matches.count
        } else {
            currentMatchIndex = (currentMatchIndex - 1 + matches.count) % matches.count
        }
        activeMatchId = matches[currentMatchIndex].id
    }
    
    var body: some View {
        HSplitView {
            yearSidebar
            
            ZStack(alignment: .topTrailing) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 20) {
                            yearHeader
                            
                            ForEach(1...12, id: \.self) { month in
                                MonthCard(
                                    store: store,
                                    month: month,
                                    year: selectedYear,
                                    isExpanded: expandedMonths.contains(month),
                                    isCollapsed: isCollapsed(month),
                                    searchText: isSearching ? searchText : "",
                                    activeMatchId: isSearching ? activeMatchId : nil,
                                    displayMode: expenseDisplayMode,
                                    onToggleExpanded: {
                                        if expandedMonths.contains(month) {
                                            expandedMonths.remove(month)
                                        } else {
                                            expandedMonths.insert(month)
                                        }
                                    },
                                    onToggleCollapsed: {
                                        toggleCollapsed(month)
                                    },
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
                    .onChange(of: activeMatchId) { _, newId in
                        if let id = newId {
                            withAnimation {
                                proxy.scrollTo(id, anchor: .center)
                            }
                        }
                    }
                }
                
                if isSearching {
                    searchBar
                        .padding([.top, .trailing], 8)
                }
            }
        }
        .onKeyPress(keys: [.init("f")], phases: .down) { keyPress in
            if keyPress.modifiers.contains(.command) {
                isSearching = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    isSearchFieldFocused = true
                }
                return .handled
            }
            return .ignored
        }
    }
    
    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            
            TextField("Search...", text: $searchText)
                .textFieldStyle(.plain)
                .focused($isSearchFieldFocused)
                .frame(width: 140)
                .onSubmit { navigateMatch(forward: true) }
                .onChange(of: searchText) { _, _ in
                    currentMatchIndex = 0
                    let matches = searchMatches
                    activeMatchId = matches.first?.id
                }
            
            if !searchText.isEmpty {
                let matches = searchMatches
                Text(matches.isEmpty ? "No matches" : "\(currentMatchIndex + 1)/\(matches.count)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize()
                
                Button { navigateMatch(forward: false) } label: {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.plain)
                .disabled(matches.isEmpty)
                
                Button { navigateMatch(forward: true) } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.plain)
                .disabled(matches.isEmpty)
            }
            
            Button {
                searchText = ""
                activeMatchId = nil
                isSearching = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
    }
    
    private var yearSidebar: some View {
        List(selection: $selectedYear) {
            Section("Years") {
                ForEach(store.availableYears, id: \.self) { year in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(String(year))
                            Spacer()
                            Text(formatCurrency(store.totalForYear(year)))
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                        if let salary = store.salary(for: year) {
                            HStack(spacing: 4) {
                                Image(systemName: "dollarsign.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.green)
                                Text("W2: \(formatCurrency(salary))")
                                    .font(.caption2)
                                    .foregroundStyle(.green)
                            }
                        }
                    }
                    .tag(year)
                    .contextMenu {
                        if store.salary(for: year) != nil {
                            Button("Edit W2 Salary") {
                                salarySheetYear = year
                                salaryInput = "\(store.salary(for: year) ?? 0)"
                                showSalarySheet = true
                            }
                            Button("Remove W2 Salary", role: .destructive) {
                                store.removeSalary(for: year)
                            }
                        } else {
                            Button("Add W2 Salary") {
                                salarySheetYear = year
                                salaryInput = ""
                                showSalarySheet = true
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .frame(minWidth: 150, maxWidth: 200)
        .sheet(isPresented: $showSalarySheet) {
            salaryEntrySheet
        }
    }

    private var salaryEntrySheet: some View {
        VStack(spacing: 16) {
            Text("W2 Salary for \(String(salarySheetYear))")
                .font(.headline)

            TextField("Annual salary", text: $salaryInput)
                .textFieldStyle(.roundedBorder)
                .frame(width: 200)
                .onSubmit {
                    saveSalaryFromSheet()
                }

            HStack {
                Button("Cancel") {
                    showSalarySheet = false
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    saveSalaryFromSheet()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(Decimal(string: salaryInput.replacingOccurrences(of: ",", with: "")) == nil)
            }
        }
        .padding(24)
    }

    private func saveSalaryFromSheet() {
        let cleaned = salaryInput.replacingOccurrences(of: ",", with: "").replacingOccurrences(of: "$", with: "")
        if let value = Decimal(string: cleaned), value > 0 {
            store.setSalary(value, for: salarySheetYear)
        }
        showSalarySheet = false
    }
    
    private var yearHeader: some View {
        VStack(spacing: 8) {
            Text(String(selectedYear))
                .font(.largeTitle.bold())
            
            Text("Total: \(formatCurrency(store.totalForYear(selectedYear)))")
                .font(.title2)
                .foregroundStyle(.secondary)

            if let salary = store.salary(for: selectedYear) {
                HStack(spacing: 4) {
                    Image(systemName: "dollarsign.circle.fill")
                        .foregroundStyle(.green)
                    Text("W2 Salary: \(formatCurrency(salary))")
                        .font(.subheadline)
                        .foregroundStyle(.green)
                }
            }
            
            Picker("Display", selection: $expenseDisplayMode) {
                ForEach(ExpenseDisplayMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(maxWidth: 250)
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
    let isExpanded: Bool
    var isCollapsed: Bool = false
    let searchText: String
    var activeMatchId: UUID? = nil
    var displayMode: BudgetView.ExpenseDisplayMode = .chronological
    let onToggleExpanded: () -> Void
    var onToggleCollapsed: () -> Void = {}
    let onEditExpense: (Expense) -> Void
    let onDeleteExpense: (Expense) -> Void
    
    @State private var expandedCategories: Set<UUID> = []
    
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
    
    private var allComplete: Bool {
        store.allInstitutionsCompleted(month: month, year: year)
    }
    
    var body: some View {
        Group {
            if isCollapsed {
                collapsedHeader
            } else {
                HStack(alignment: .top, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        monthHeader
                        
                        if !expenses.isEmpty {
                            if isExpanded && displayMode == .byCategory {
                                Divider()
                                expenseListByCategory
                            } else {
                                Divider()
                                categoryBreakdown
                                
                                if isExpanded {
                                    Divider()
                                    expenseList
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    
                    Divider()
                    InstitutionChecklistView(store: store, month: month, year: year)
                        .frame(width: allComplete ? nil : 200)
                }
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(allComplete ? Color.green.opacity(0.45) : .clear, lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
    
    private var monthHeader: some View {
        HStack(spacing: 0) {
            Button {
                if !expenses.isEmpty {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        onToggleExpanded()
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
            
            if allComplete {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        onToggleCollapsed()
                    }
                } label: {
                    Image(systemName: "rectangle.compress.vertical")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Collapse month")
                .padding(.trailing)
            }
        }
    }
    
    private var collapsedHeader: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                onToggleCollapsed()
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
                }
                
                Image(systemName: "rectangle.expand.vertical")
                    .foregroundStyle(.secondary)
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Expand month")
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
                    searchText: searchText,
                    isActiveMatch: activeMatchId == expense.id,
                    onEdit: { onEditExpense(expense) },
                    onDelete: { onDeleteExpense(expense) }
                )
                .id(expense.id)
                
                if expense.id != expenses.last?.id {
                    Divider()
                        .padding(.leading)
                }
            }
        }
    }
    
    private var expenseListByCategory: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(categoryTotals, id: \.0.id) { category, amount in
                let categoryExpenses = expenses
                    .filter { $0.categoryId == category.id }
                    .sorted { $0.dateCreated > $1.dateCreated }
                let isCatExpanded = expandedCategories.contains(category.id)
                
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if isCatExpanded {
                                expandedCategories.remove(category.id)
                            } else {
                                expandedCategories.insert(category.id)
                            }
                        }
                    } label: {
                        HStack {
                            Circle()
                                .fill(colorForCategory(category))
                                .frame(width: 8, height: 8)
                            
                            Text(category.name)
                                .font(.subheadline.weight(.medium))
                            
                            Text("\(categoryExpenses.count)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            
                            Spacer()
                            
                            Text(formatCurrency(amount))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            
                            Image(systemName: isCatExpanded ? "chevron.up" : "chevron.down")
                                .foregroundStyle(.secondary)
                                .font(.caption2)
                        }
                        .padding(.horizontal)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    
                    if isCatExpanded {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(categoryExpenses) { expense in
                                Divider()
                                    .padding(.leading, 24)
                                
                                ExpenseRow(
                                    expense: expense,
                                    categoryName: category.name,
                                    searchText: searchText,
                                    isActiveMatch: activeMatchId == expense.id,
                                    onEdit: { onEditExpense(expense) },
                                    onDelete: { onDeleteExpense(expense) }
                                )
                                .id(expense.id)
                                .padding(.leading, 8)
                            }
                        }
                    }
                }
                
                if category.id != categoryTotals.last?.0.id {
                    Divider()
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
    var searchText: String = ""
    var isActiveMatch: Bool = false
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    @State private var isHovering = false
    
    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: expense.dateCreated)
    }
    
    private var isSearchMatch: Bool {
        guard !searchText.isEmpty else { return false }
        let query = searchText.lowercased()
        let amountStr = formatCurrency(expense.amount).lowercased()
        let rawAmount = "\(expense.amount)"
        if amountStr.contains(query) || rawAmount.contains(query) { return true }
        if expense.note.lowercased().contains(query) { return true }
        return false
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
                
                Text(formattedDate)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            
            Spacer()
            
            Text(formatCurrency(expense.amount))
                .font(.subheadline.weight(.medium))
            
            if isHovering {
                Button {
                    onDelete()
                } label: {
                    Image(systemName: "trash")
                        .foregroundStyle(.red)
                }
                .buttonStyle(.borderless)
                .transition(.opacity)
            }
        }
        .padding()
        .contentShape(Rectangle())
        .onTapGesture {
            onEdit()
        }
        .background(
            isActiveMatch ? Color.yellow.opacity(0.35) :
            (isSearchMatch ? Color.yellow.opacity(0.15) :
            (isHovering ? Color(nsColor: .controlBackgroundColor).opacity(0.5) : .clear))
        )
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

struct InstitutionChecklistView: View {
    var store: BudgetStore
    let month: Int
    let year: Int
    
    @State private var newInstitutionName = ""
    @State private var isAddingNew = false
    @State private var hoveredInstitutionId: UUID?
    @FocusState private var isNameFieldFocused: Bool
    
    private var allComplete: Bool {
        store.allInstitutionsCompleted(month: month, year: year)
    }
    
    private var sortedInstitutions: [TrackingInstitution] {
        store.institutionsForMonth(month, year: year)
    }
    
    var body: some View {
        if allComplete {
            minimizedView
        } else {
            expandedView
        }
    }
    
    private var minimizedView: some View {
        VStack(spacing: 4) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.title3)
            Text("\(sortedInstitutions.count)/\(sortedInstitutions.count)")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }
    
    private var expandedView: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tracking")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                
                Spacer()
                
                if !sortedInstitutions.isEmpty {
                    let completed = store.completedInstitutionCount(month: month, year: year)
                    Text("\(completed)/\(sortedInstitutions.count)")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            }
            
            ForEach(sortedInstitutions) { institution in
                let isCompleted = store.isInstitutionCompleted(institution.id, month: month, year: year)
                
                HStack(spacing: 6) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            store.toggleInstitutionCompletion(institution.id, month: month, year: year)
                        }
                    } label: {
                        Image(systemName: isCompleted ? "checkmark.square.fill" : "square")
                            .foregroundStyle(isCompleted ? .green : .secondary)
                            .font(.body)
                    }
                    .buttonStyle(.plain)
                    
                    Text(institution.name)
                        .font(.caption)
                        .strikethrough(isCompleted)
                        .foregroundStyle(isCompleted ? .secondary : .primary)
                    
                    Spacer()
                    
                    if hoveredInstitutionId == institution.id {
                        Button {
                            store.deleteTrackingInstitution(institution, fromMonth: month, year: year)
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .transition(.opacity)
                    }
                }
                .padding(.vertical, 1)
                .contentShape(Rectangle())
                .onHover { hovering in
                    withAnimation(.easeInOut(duration: 0.1)) {
                        hoveredInstitutionId = hovering ? institution.id : nil
                    }
                }
            }
            
            Divider()
            
            if isAddingNew {
                HStack(spacing: 4) {
                    TextField("Name", text: $newInstitutionName)
                        .textFieldStyle(.plain)
                        .font(.caption)
                        .focused($isNameFieldFocused)
                        .onSubmit {
                            addInstitution()
                        }
                    
                    Button {
                        addInstitution()
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .foregroundStyle(.green)
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .disabled(newInstitutionName.trimmingCharacters(in: .whitespaces).isEmpty)
                    
                    Button {
                        isAddingNew = false
                        newInstitutionName = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button {
                    isAddingNew = true
                    isNameFieldFocused = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                            .font(.caption2)
                        Text("Add account")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
    }
    
    private func addInstitution() {
        let trimmed = newInstitutionName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        store.addTrackingInstitution(name: trimmed, month: month, year: year)
        newInstitutionName = ""
        isAddingNew = false
    }
}

#Preview {
    ContentView(store: BudgetStore())
}
