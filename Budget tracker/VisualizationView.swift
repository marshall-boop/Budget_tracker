//
//  VisualizationView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI
import Charts

struct VisualizationView: View {
    var store: BudgetStore
    
    @State private var selectedYear: Int
    @State private var chartType: ChartType = .monthlySpending
    @State private var selectedCategoryId: UUID?
    @State private var excludeInvestments: Bool = false
    
    private var excludedCategoryId: UUID? {
        excludeInvestments ? store.investmentsCategoryId : nil
    }
    
    init(store: BudgetStore) {
        self.store = store
        let currentYear = Calendar.current.component(.year, from: Date())
        _selectedYear = State(initialValue: currentYear)
    }
    
    enum ChartType: String, CaseIterable {
        case monthlySpending = "Monthly Spending"
        case categoryBreakdown = "Category Breakdown"
        case yearComparison = "Year Comparison"
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                headerSection
                controlsSection
                chartSection
            }
            .padding()
        }
        .frame(minWidth: 600)
    }
    
    private var headerSection: some View {
        VStack(spacing: 4) {
            Text("Visualizations")
                .font(.largeTitle.bold())
            Text("Interactive charts and graphs")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom)
    }
    
    private var controlsSection: some View {
        HStack {
            Picker("Chart Type", selection: $chartType) {
                ForEach(ChartType.allCases, id: \.self) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 400)
            
            Spacer()
            
            Toggle(isOn: $excludeInvestments) {
                Label("Exclude Investments", systemImage: "chart.line.downtrend.xyaxis")
            }
            .toggleStyle(.checkbox)
            .help("Remove the Investments category from all charts")
            
            if chartType != .yearComparison {
                Picker("Year", selection: $selectedYear) {
                    ForEach(store.availableYears, id: \.self) { year in
                        Text(String(year)).tag(year)
                    }
                }
                .frame(minWidth: 80)
                .fixedSize()
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    @ViewBuilder
    private var chartSection: some View {
        switch chartType {
        case .monthlySpending:
            monthlySpendingChart
        case .categoryBreakdown:
            categoryBreakdownChart
        case .yearComparison:
            yearComparisonChart
        }
    }
    
    private var monthlySpendingChart: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Monthly Spending - \(String(selectedYear))")
                .font(.headline)
            
            let data = monthlyDataWithInvestments(for: selectedYear)
            
            if data.allSatisfy({ $0.amount == 0 }) {
                emptyChartPlaceholder
            } else {
                Chart(data) { item in
                    if !excludeInvestments && item.investmentAmount > 0 {
                        BarMark(
                            x: .value("Month", item.monthName),
                            y: .value("Non-Investment", item.nonInvestmentDouble)
                        )
                        .foregroundStyle(item.month <= store.currentMonth && selectedYear == store.currentYear ? Color.blue : Color.blue.opacity(0.3))
                        
                        BarMark(
                            x: .value("Month", item.monthName),
                            y: .value("Investment", item.investmentDouble)
                        )
                        .foregroundStyle(item.month <= store.currentMonth && selectedYear == store.currentYear ? Color.green : Color.green.opacity(0.3))
                    } else {
                        BarMark(
                            x: .value("Month", item.monthName),
                            y: .value("Amount", item.amountDouble)
                        )
                        .foregroundStyle(item.month <= store.currentMonth && selectedYear == store.currentYear ? Color.blue : Color.blue.opacity(0.3))
                        .cornerRadius(4)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(formatCurrencyShort(amount))
                            }
                        }
                    }
                }
                .frame(height: 300)
                
                monthlySpendingLegend
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var monthlySpendingLegend: some View {
        HStack(spacing: 16) {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 8, height: 8)
                Text(excludeInvestments ? "Spending" : "Other Spending")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            if !excludeInvestments {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("Investments")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            if selectedYear == store.currentYear {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.blue.opacity(0.3))
                        .frame(width: 8, height: 8)
                    Text("Future months")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
    
    private var categoryBreakdownChart: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Spending by Category - \(String(selectedYear))")
                    .font(.headline)
                
                let data = categoryData(for: selectedYear)
                
                if data.isEmpty {
                    emptyChartPlaceholder
                } else {
                    HStack(alignment: .top, spacing: 32) {
                        Chart(data) { item in
                            SectorMark(
                                angle: .value("Amount", item.amountDouble),
                                innerRadius: .ratio(0.5),
                                angularInset: 1.5
                            )
                            .foregroundStyle(by: .value("Category", item.categoryName))
                            .cornerRadius(4)
                        }
                        .chartLegend(.hidden)
                        .frame(width: 250, height: 250)
                        .fixedSize()
                        
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(data.prefix(10)) { item in
                                HStack {
                                    Circle()
                                        .fill(colorForIndex(data.firstIndex(where: { $0.id == item.id }) ?? 0))
                                        .frame(width: 10, height: 10)
                                    
                                    Text(item.categoryName)
                                        .font(.subheadline)
                                    
                                    Spacer()
                                    
                                    Text(formatCurrency(item.amount))
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    
                                    Text("(\(formatPercent(item.percentage)))")
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding()
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12))
            
            categoryTrendChart
        }
    }
    
    private var categoryTrendChart: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Category Trend Over Years")
                    .font(.headline)
                
                Spacer()
                
                Picker("Category", selection: $selectedCategoryId) {
                    Text("Select a category")
                        .tag(nil as UUID?)
                    ForEach(store.categories) { category in
                        Text(category.name)
                            .tag(category.id as UUID?)
                    }
                }
                .frame(minWidth: 150)
                .fixedSize()
            }
            
            if let categoryId = selectedCategoryId, let category = store.category(for: categoryId) {
                let trendData = categoryTrendData(for: categoryId)
                
                if trendData.isEmpty || trendData.allSatisfy({ $0.total == 0 }) {
                    VStack(spacing: 12) {
                        Image(systemName: "chart.line.uptrend.xyaxis")
                            .font(.system(size: 48))
                            .foregroundStyle(.tertiary)
                        
                        Text("No data for \(category.name)")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        
                        Text("Add expenses in this category to see trends")
                            .font(.subheadline)
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 250)
                } else {
                    Chart(trendData) { item in
                        LineMark(
                            x: .value("Year", String(item.year)),
                            y: .value("Amount", item.totalDouble)
                        )
                        .foregroundStyle(Color.blue)
                        .symbol(Circle())
                        .symbolSize(100)
                        .interpolationMethod(.linear)
                        
                        AreaMark(
                            x: .value("Year", String(item.year)),
                            y: .value("Amount", item.totalDouble)
                        )
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.3), Color.blue.opacity(0.05)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .interpolationMethod(.linear)
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading) { value in
                            AxisGridLine()
                            AxisValueLabel {
                                if let amount = value.as(Double.self) {
                                    Text(formatCurrencyShort(amount))
                                }
                            }
                        }
                    }
                    .frame(height: 250)
                    
                    categoryTrendSummary(for: categoryId, category: category, trendData: trendData)
                }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 48))
                        .foregroundStyle(.tertiary)
                    
                    Text("Select a category")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    
                    Text("Choose a category above to see spending trends across years")
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 250)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func categoryTrendSummary(for categoryId: UUID, category: Category, trendData: [CategoryYearDataPoint]) -> some View {
        let sortedData = trendData.sorted { $0.year < $1.year }
        let currentYearData = sortedData.first { $0.year == store.currentYear }
        let previousYearData = sortedData.first { $0.year == store.currentYear - 1 }
        
        let yearOverYearChange: Decimal? = {
            guard let current = currentYearData, let previous = previousYearData, previous.total > 0 else { return nil }
            return ((current.total - previous.total) / previous.total) * 100
        }()
        
        let averageSpending = trendData.reduce(Decimal.zero) { $0 + $1.total } / Decimal(max(trendData.count, 1))
        let maxYear = trendData.max { $0.total < $1.total }
        let minYear = trendData.filter { $0.total > 0 }.min { $0.total < $1.total }
        
        return HStack(spacing: 24) {
            VStack(spacing: 4) {
                Text("Average/Year")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(formatCurrency(averageSpending))
                    .font(.subheadline.weight(.semibold))
            }
            
            Divider()
                .frame(height: 30)
            
            if let change = yearOverYearChange {
                VStack(spacing: 4) {
                    Text("vs Last Year")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 2) {
                        Image(systemName: change >= 0 ? "arrow.up" : "arrow.down")
                            .font(.caption)
                        Text(formatPercent(abs(change)))
                            .font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(change >= 0 ? .red : .green)
                }
                
                Divider()
                    .frame(height: 30)
            }
            
            if let maxYear = maxYear, maxYear.total > 0 {
                VStack(spacing: 4) {
                    Text("Highest Year")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(String(maxYear.year)): \(formatCurrency(maxYear.total))")
                        .font(.subheadline.weight(.semibold))
                }
                
                Divider()
                    .frame(height: 30)
            }
            
            if let minYear = minYear {
                VStack(spacing: 4) {
                    Text("Lowest Year")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(String(minYear.year)): \(formatCurrency(minYear.total))")
                        .font(.subheadline.weight(.semibold))
                }
            }
            
            Spacer()
        }
        .padding(.top, 8)
    }
    
    private var yearComparisonChart: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Year-over-Year Comparison")
                .font(.headline)
            
            let data = yearComparisonDataWithInvestments()
            
            if data.isEmpty {
                emptyChartPlaceholder
            } else {
                Chart(data) { item in
                    if !excludeInvestments && item.investmentAmount > 0 {
                        BarMark(
                            x: .value("Year", String(item.year)),
                            y: .value("Non-Investment", item.nonInvestmentDouble)
                        )
                        .foregroundStyle(item.year == store.currentYear ? Color.purple : Color.blue)
                        
                        BarMark(
                            x: .value("Year", String(item.year)),
                            y: .value("Investment", item.investmentDouble)
                        )
                        .foregroundStyle(Color.green)
                        
                        if item.year == store.currentYear && item.projectedDouble > item.amountDouble {
                            BarMark(
                                x: .value("Year", String(item.year)),
                                y: .value("Projected", item.projectedDouble - item.amountDouble)
                            )
                            .foregroundStyle(Color.purple.opacity(0.3))
                        }
                    } else {
                        BarMark(
                            x: .value("Year", String(item.year)),
                            y: .value("Amount", item.amountDouble)
                        )
                        .foregroundStyle(item.year == store.currentYear ? Color.purple : Color.blue)
                        .cornerRadius(4)
                        
                        if item.year == store.currentYear && item.projectedDouble > item.amountDouble {
                            BarMark(
                                x: .value("Year", String(item.year)),
                                y: .value("Projected", item.projectedDouble - item.amountDouble)
                            )
                            .foregroundStyle(Color.purple.opacity(0.3))
                            .cornerRadius(4)
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let amount = value.as(Double.self) {
                                Text(formatCurrencyShort(amount))
                            }
                        }
                    }
                }
                .frame(height: 300)
                
                yearComparisonLegend
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var yearComparisonLegend: some View {
        HStack(spacing: 16) {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 8, height: 8)
                Text(excludeInvestments ? "Total spending" : "Other spending")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            if !excludeInvestments {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 8, height: 8)
                    Text("Investments")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.purple)
                    .frame(width: 8, height: 8)
                Text("Current year (actual)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.purple.opacity(0.3))
                    .frame(width: 8, height: 8)
                Text("Projected")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    private var emptyChartPlaceholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "chart.bar")
                .font(.system(size: 48))
                .foregroundStyle(.tertiary)
            
            Text("No data available")
                .font(.headline)
                .foregroundStyle(.secondary)
            
            Text("Add some expenses to see visualizations")
                .font(.subheadline)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 250)
    }
    
    private func monthlyData(for year: Int) -> [MonthlyDataPoint] {
        (1...12).map { month in
            let amount = store.filteredTotalForMonth(month, year: year, excluding: excludedCategoryId)
            return MonthlyDataPoint(
                month: month,
                monthName: Calendar.current.shortMonthSymbols[month - 1],
                amount: amount,
                investmentAmount: 0
            )
        }
    }
    
    private func monthlyDataWithInvestments(for year: Int) -> [MonthlyDataPoint] {
        let investmentId = store.investmentsCategoryId
        
        return (1...12).map { month in
            let totalAmount = store.totalForMonth(month, year: year)
            var investmentAmount: Decimal = 0
            
            if let investmentId = investmentId {
                investmentAmount = store.expensesForMonth(month, year: year)
                    .filter { $0.categoryId == investmentId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            }
            
            let displayAmount = excludeInvestments ? (totalAmount - investmentAmount) : totalAmount
            let displayInvestment = excludeInvestments ? Decimal.zero : investmentAmount
            
            return MonthlyDataPoint(
                month: month,
                monthName: Calendar.current.shortMonthSymbols[month - 1],
                amount: displayAmount,
                investmentAmount: displayInvestment
            )
        }
    }
    
    private func categoryData(for year: Int) -> [CategoryDataPoint] {
        let totals: [(Category, Decimal)]
        if excludeInvestments {
            totals = store.filteredTotalByCategoryForYear(year, excluding: store.investmentsCategoryId)
        } else {
            totals = store.totalByCategoryForYear(year)
        }
        
        let positiveTotals = totals.filter { $0.1 > 0 }
        let totalAmount = positiveTotals.reduce(Decimal.zero) { $0 + $1.1 }
        
        guard totalAmount > 0 else { return [] }
        
        return positiveTotals.map { category, amount in
            let percentage = (amount / totalAmount) * 100
            return CategoryDataPoint(
                categoryName: category.name,
                amount: amount,
                percentage: percentage
            )
        }
    }
    
    private func yearComparisonData() -> [YearDataPoint] {
        store.availableYears.sorted().map { year in
            let total = store.filteredTotalForYear(year, excluding: excludedCategoryId)
            let projected = year == store.currentYear ? store.filteredProjectedYearTotal(for: year, excluding: excludedCategoryId) : total
            return YearDataPoint(year: year, amount: total, projected: projected, investmentAmount: 0)
        }
    }
    
    private func yearComparisonDataWithInvestments() -> [YearDataPoint] {
        let investmentId = store.investmentsCategoryId
        
        return store.availableYears.sorted().map { year in
            let totalAmount = store.totalForYear(year)
            var investmentAmount: Decimal = 0
            
            if let investmentId = investmentId {
                investmentAmount = store.expensesForYear(year)
                    .filter { $0.categoryId == investmentId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            }
            
            let displayAmount = excludeInvestments ? (totalAmount - investmentAmount) : totalAmount
            let displayInvestment = excludeInvestments ? Decimal.zero : investmentAmount
            let projected = year == store.currentYear ? store.projectedYearTotal(for: year) : totalAmount
            
            return YearDataPoint(year: year, amount: displayAmount, projected: projected, investmentAmount: displayInvestment)
        }
    }
    
    private func categoryTrendData(for categoryId: UUID) -> [CategoryYearDataPoint] {
        store.availableYears.sorted().map { year in
            let yearExpenses = store.filteredExpensesForYear(year, excluding: excludedCategoryId)
            let categoryTotal = yearExpenses
                .filter { $0.categoryId == categoryId }
                .reduce(Decimal.zero) { $0 + $1.amount }
            return CategoryYearDataPoint(year: year, total: categoryTotal)
        }
    }
    
    private func colorForIndex(_ index: Int) -> Color {
        let colors: [Color] = [.blue, .green, .orange, .purple, .pink, .cyan, .indigo, .mint, .teal, .yellow]
        return colors[index % colors.count]
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0"
    }
    
    private func formatCurrencyShort(_ amount: Double) -> String {
        if amount >= 1000 {
            return "$\(Int(amount / 1000))k"
        }
        return "$\(Int(amount))"
    }
    
    private func formatPercent(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 1
        return "\(formatter.string(from: value as NSDecimalNumber) ?? "0")%"
    }
}

struct MonthlyDataPoint: Identifiable {
    let id = UUID()
    let month: Int
    let monthName: String
    let amount: Decimal
    let investmentAmount: Decimal
    
    var amountDouble: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
    
    var investmentDouble: Double {
        NSDecimalNumber(decimal: investmentAmount).doubleValue
    }
    
    var nonInvestmentAmount: Decimal {
        amount - investmentAmount
    }
    
    var nonInvestmentDouble: Double {
        NSDecimalNumber(decimal: nonInvestmentAmount).doubleValue
    }
}

struct CategoryDataPoint: Identifiable {
    let id = UUID()
    let categoryName: String
    let amount: Decimal
    let percentage: Decimal
    
    var amountDouble: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
}

struct YearDataPoint: Identifiable {
    let id = UUID()
    let year: Int
    let amount: Decimal
    let projected: Decimal
    let investmentAmount: Decimal
    
    var amountDouble: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
    
    var projectedDouble: Double {
        NSDecimalNumber(decimal: projected).doubleValue
    }
    
    var investmentDouble: Double {
        NSDecimalNumber(decimal: investmentAmount).doubleValue
    }
    
    var nonInvestmentAmount: Decimal {
        amount - investmentAmount
    }
    
    var nonInvestmentDouble: Double {
        NSDecimalNumber(decimal: nonInvestmentAmount).doubleValue
    }
}

struct CategoryYearDataPoint: Identifiable {
    let id = UUID()
    let year: Int
    let total: Decimal
    
    var totalDouble: Double {
        NSDecimalNumber(decimal: total).doubleValue
    }
}

#Preview {
    VisualizationView(store: BudgetStore())
}
