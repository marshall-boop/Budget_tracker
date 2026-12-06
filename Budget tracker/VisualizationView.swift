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
    @State private var selectedCategoryIds: Set<UUID> = []
    @State private var showCategoryDropdown = false
    @State private var excludeInvestments: Bool = false
    @State private var excludeHousing: Bool = false
    @State private var categoryTrendByMonth: Bool = false
    
    private var excludedCategoryIds: [UUID] {
        var ids: [UUID] = []
        if excludeInvestments, let investmentsId = store.investmentsCategoryId {
            ids.append(investmentsId)
        }
        if excludeHousing, let housingId = store.housingCategoryId {
            ids.append(housingId)
        }
        return ids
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
            
            Toggle(isOn: $excludeHousing) {
                Label("Exclude Housing Costs", systemImage: "house")
            }
            .toggleStyle(.checkbox)
            .help("Remove the Rent and Recurring Home Expenses category from all charts")
            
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
            
            let data = monthlyDataWithHighlights(for: selectedYear)
            let hasHighlights = !excludeInvestments || !excludeHousing
            
            if data.allSatisfy({ $0.amount == 0 }) {
                emptyChartPlaceholder
            } else {
                let monthlySalaryValue = store.postTaxMonthlySalary(for: selectedYear)

                Chart {
                    ForEach(data) { item in
                        let isPastOrCurrent = item.month <= store.currentMonth && selectedYear == store.currentYear

                        if hasHighlights && (item.investmentAmount > 0 || item.housingAmount > 0) {
                            BarMark(
                                x: .value("Month", item.monthName),
                                y: .value("Other", item.otherDouble)
                            )
                            .foregroundStyle(isPastOrCurrent ? Color.blue : Color.blue.opacity(0.3))

                            if !excludeHousing && item.housingAmount > 0 {
                                BarMark(
                                    x: .value("Month", item.monthName),
                                    y: .value("Housing", item.housingDouble)
                                )
                                .foregroundStyle(isPastOrCurrent ? Color.orange : Color.orange.opacity(0.3))
                            }

                            if !excludeInvestments && item.investmentAmount > 0 {
                                BarMark(
                                    x: .value("Month", item.monthName),
                                    y: .value("Investment", item.investmentDouble)
                                )
                                .foregroundStyle(isPastOrCurrent ? Color.green : Color.green.opacity(0.3))
                            }
                        } else {
                            BarMark(
                                x: .value("Month", item.monthName),
                                y: .value("Amount", item.amountDouble)
                            )
                            .foregroundStyle(isPastOrCurrent ? Color.blue : Color.blue.opacity(0.3))
                            .cornerRadius(4)
                        }
                    }

                    if let ms = monthlySalaryValue {
                        RuleMark(y: .value("Monthly Salary", NSDecimalNumber(decimal: ms).doubleValue))
                            .foregroundStyle(.green)
                            .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [6, 3]))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Take-home \(formatCurrencyShort(NSDecimalNumber(decimal: ms).doubleValue))/mo")
                                    .font(.caption2)
                                    .foregroundStyle(.green)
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
                
                monthlySpendingLegend(showSalary: monthlySalaryValue != nil)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func monthlySpendingLegend(showSalary: Bool) -> some View {
        HStack(spacing: 16) {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 8, height: 8)
                Text(excludeInvestments && excludeHousing ? "Spending" : "Other Spending")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            if !excludeHousing {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 8, height: 8)
                    Text("Housing Costs")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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

            if showSalary {
                HStack(spacing: 4) {
                    Rectangle()
                        .fill(Color.green)
                        .frame(width: 12, height: 2)
                    Text("Est. take-home / mo")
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
                Text("Category Trend")
                    .font(.headline)
                
                Spacer()
                
                categoryMultiSelectDropdown
                
                Toggle("By Year", isOn: Binding(
                    get: { !categoryTrendByMonth },
                    set: { if $0 { categoryTrendByMonth = false } }
                ))
                .toggleStyle(.checkbox)
                
                Toggle("By Month", isOn: Binding(
                    get: { categoryTrendByMonth },
                    set: { if $0 { categoryTrendByMonth = true } }
                ))
                .toggleStyle(.checkbox)
            }
            
            if selectedCategoryIds.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 48))
                        .foregroundStyle(.tertiary)
                    
                    Text("Select categories")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                    
                    Text("Choose one or more categories above to see spending trends")
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 250)
            } else if categoryTrendByMonth {
                categoryTrendMonthlyChart
            } else {
                categoryTrendYearlyChart
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    @ViewBuilder
    private var categoryTrendYearlyChart: some View {
        let trendData = multiCategoryTrendData(for: selectedCategoryIds)
        
        if trendData.isEmpty || trendData.allSatisfy({ $0.total == 0 }) {
            VStack(spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 48))
                    .foregroundStyle(.tertiary)
                
                Text("No data for selected categories")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                
                Text("Add expenses in these categories to see trends")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 250)
        } else if selectedCategoryIds.count == 1,
                  let categoryId = selectedCategoryIds.first,
                  let category = store.category(for: categoryId) {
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
            
            categoryTrendSummary(for: categoryId, category: category, trendData: categoryTrendData(for: categoryId))
        } else {
            Chart(trendData) { item in
                LineMark(
                    x: .value("Year", String(item.year)),
                    y: .value("Amount", item.totalDouble)
                )
                .foregroundStyle(by: .value("Category", item.categoryName))
                .symbol(by: .value("Category", item.categoryName))
                .symbolSize(80)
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
        }
    }
    
    @ViewBuilder
    private var categoryTrendMonthlyChart: some View {
        let trendData = multiCategoryMonthlyTrendData(for: selectedCategoryIds, year: selectedYear)
        
        if trendData.isEmpty || trendData.allSatisfy({ $0.total == 0 }) {
            VStack(spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 48))
                    .foregroundStyle(.tertiary)
                
                Text("No data for selected categories in \(String(selectedYear))")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                
                Text("Add expenses in these categories to see monthly trends")
                    .font(.subheadline)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 250)
        } else if selectedCategoryIds.count == 1 {
            Chart(trendData) { item in
                LineMark(
                    x: .value("Month", item.monthName),
                    y: .value("Amount", item.totalDouble)
                )
                .foregroundStyle(Color.blue)
                .symbol(Circle())
                .symbolSize(100)
                .interpolationMethod(.linear)
                
                AreaMark(
                    x: .value("Month", item.monthName),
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
            .chartXAxis {
                AxisMarks(values: .automatic) { _ in
                    AxisGridLine()
                    AxisValueLabel()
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
            .frame(height: 250)
        } else {
            Chart(trendData) { item in
                LineMark(
                    x: .value("Month", item.monthName),
                    y: .value("Amount", item.totalDouble)
                )
                .foregroundStyle(by: .value("Category", item.categoryName))
                .symbol(by: .value("Category", item.categoryName))
                .symbolSize(80)
                .interpolationMethod(.linear)
            }
            .chartXAxis {
                AxisMarks(values: .automatic) { _ in
                    AxisGridLine()
                    AxisValueLabel()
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
            .frame(height: 250)
        }
    }
    
    private var categoryMultiSelectDropdown: some View {
        VStack(alignment: .trailing, spacing: 0) {
            Button {
                showCategoryDropdown.toggle()
            } label: {
                HStack(spacing: 6) {
                    if selectedCategoryIds.isEmpty {
                        Text("Select categories...")
                            .foregroundStyle(.secondary)
                    } else if selectedCategoryIds.count == 1,
                              let id = selectedCategoryIds.first,
                              let cat = store.category(for: id) {
                        Text(cat.name)
                    } else {
                        Text("\(selectedCategoryIds.count) categories")
                    }
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .popover(isPresented: $showCategoryDropdown, arrowEdge: .bottom) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(store.sortedCategories) { category in
                            Button {
                                if selectedCategoryIds.contains(category.id) {
                                    selectedCategoryIds.remove(category.id)
                                } else {
                                    selectedCategoryIds.insert(category.id)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: selectedCategoryIds.contains(category.id) ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(selectedCategoryIds.contains(category.id) ? .blue : .secondary)
                                        .font(.body)
                                    
                                    Text(category.name)
                                        .foregroundStyle(.primary)
                                    
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
                .frame(width: 220)
                .frame(maxHeight: 300)
            }
        }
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
            
            VStack(spacing: 4) {
                Text("Total Spend")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(formatCurrency(trendData.reduce(Decimal.zero) { $0 + $1.total }))
                    .font(.subheadline.weight(.semibold))
            }
            
            Divider()
                .frame(height: 30)
            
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
            
            let data = yearComparisonDataWithHighlights()
            let hasHighlights = !excludeInvestments || !excludeHousing
            
            if data.isEmpty {
                emptyChartPlaceholder
            } else {
                let hasSalaryData = data.contains { store.postTaxSalary(for: $0.year) != nil }

                Chart {
                    ForEach(data) { item in
                        let isCurrentYear = item.year == store.currentYear

                        if hasHighlights && (item.investmentAmount > 0 || item.housingAmount > 0) {
                            BarMark(
                                x: .value("Year", String(item.year)),
                                y: .value("Other", item.otherDouble)
                            )
                            .foregroundStyle(isCurrentYear ? Color.purple : Color.blue)

                            if !excludeHousing && item.housingAmount > 0 {
                                BarMark(
                                    x: .value("Year", String(item.year)),
                                    y: .value("Housing", item.housingDouble)
                                )
                                .foregroundStyle(Color.orange)
                            }

                            if !excludeInvestments && item.investmentAmount > 0 {
                                BarMark(
                                    x: .value("Year", String(item.year)),
                                    y: .value("Investment", item.investmentDouble)
                                )
                                .foregroundStyle(Color.green)
                            }

                            if isCurrentYear && item.projectedDouble > item.amountDouble {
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
                            .foregroundStyle(isCurrentYear ? Color.purple : Color.blue)
                            .cornerRadius(4)

                            if isCurrentYear && item.projectedDouble > item.amountDouble {
                                BarMark(
                                    x: .value("Year", String(item.year)),
                                    y: .value("Projected", item.projectedDouble - item.amountDouble)
                                )
                                .foregroundStyle(Color.purple.opacity(0.3))
                                .cornerRadius(4)
                            }
                        }

                        if let postTax = store.postTaxSalary(for: item.year) {
                            PointMark(
                                x: .value("Year", String(item.year)),
                                y: .value("Take-home", NSDecimalNumber(decimal: postTax).doubleValue)
                            )
                            .symbol {
                                Image(systemName: "line.horizontal")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.green)
                            }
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
                
                yearComparisonLegend(showSalary: hasSalaryData)
                
                netGainLossSection(data: data)
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func netGainLossSection(data: [YearDataPoint]) -> some View {
        let points = netGainLossData(data: data)
        
        return VStack(alignment: .leading, spacing: 12) {
            Divider()
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Net Gain/Loss")
                    .font(.subheadline.weight(.semibold))
                
                Text("Money spent vs. estimated take-home salary")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            if points.isEmpty {
                Text("Add a salary in the budget section to see net gain/loss")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                let yDomain = netGainLossYDomain(points: points)
                
                Chart {
                    RuleMark(y: .value("Break even", 0))
                        .foregroundStyle(Color.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    
                    ForEach(points) { point in
                        LineMark(
                            x: .value("Year", String(point.year)),
                            y: .value("Net", point.percentDouble)
                        )
                        .foregroundStyle(Color.blue)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                        .interpolationMethod(.linear)
                        
                        PointMark(
                            x: .value("Year", String(point.year)),
                            y: .value("Net", point.percentDouble)
                        )
                        .foregroundStyle(point.isGain ? Color.green : Color.red)
                        .symbolSize(80)
                    }
                }
                .chartYScale(domain: yDomain)
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                        AxisValueLabel {
                            if let percent = value.as(Double.self) {
                                Text("\(Int(percent))%")
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks { value in
                        AxisValueLabel {
                            if let yearString = value.as(String.self),
                               let point = points.first(where: { String($0.year) == yearString }) {
                                VStack(spacing: 1) {
                                    Text(yearString)
                                    Text("\(point.isGain ? "+" : "-")\(formatCurrency(abs(point.net)))")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(point.isGain ? Color.green : Color.red)
                                }
                            }
                        }
                    }
                }
                .frame(height: 200)
            }
        }
        .padding(.top, 4)
    }
    
    private func netGainLossYDomain(points: [NetGainLossDataPoint]) -> ClosedRange<Double> {
        let values = points.map(\.percentDouble)
        guard let low = values.min(), let high = values.max() else { return -10...10 }
        
        let span = high - low
        let padding = span > 0 ? span * 0.1 : max(abs(high) * 0.1, 1)
        return (low - padding)...(high + padding)
    }
    
    private func netGainLossData(data: [YearDataPoint]) -> [NetGainLossDataPoint] {
        data.compactMap { item in
            guard let postTax = store.postTaxSalary(for: item.year), postTax != 0 else { return nil }
            let net = postTax - item.amount
            return NetGainLossDataPoint(
                year: item.year,
                net: net,
                percent: (net / postTax) * 100
            )
        }
    }
    
    private func yearComparisonLegend(showSalary: Bool) -> some View {
        HStack(spacing: 16) {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 8, height: 8)
                Text(excludeInvestments && excludeHousing ? "Total spending" : "Other spending")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            if !excludeHousing {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 8, height: 8)
                    Text("Housing Costs")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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

            if showSalary {
                HStack(spacing: 4) {
                    Image(systemName: "line.horizontal")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(.green)
                    Text("Est. take-home")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
    
    private func monthlyDataWithHighlights(for year: Int) -> [MonthlyDataPoint] {
        let investmentId = store.investmentsCategoryId
        let housingId = store.housingCategoryId
        
        return (1...12).map { month in
            let expenses = store.expensesForMonth(month, year: year)
            let totalAmount = expenses.reduce(Decimal.zero) { $0 + $1.amount }
            
            var investmentAmount: Decimal = 0
            if let investmentId = investmentId {
                investmentAmount = expenses
                    .filter { $0.categoryId == investmentId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            }
            
            var housingAmount: Decimal = 0
            if let housingId = housingId {
                housingAmount = expenses
                    .filter { $0.categoryId == housingId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            }
            
            var displayAmount = totalAmount
            var displayInvestment: Decimal = 0
            var displayHousing: Decimal = 0
            
            if excludeInvestments {
                displayAmount -= investmentAmount
            } else {
                displayInvestment = investmentAmount
            }
            
            if excludeHousing {
                displayAmount -= housingAmount
            } else {
                displayHousing = housingAmount
            }
            
            return MonthlyDataPoint(
                month: month,
                monthName: Calendar.current.shortMonthSymbols[month - 1],
                amount: displayAmount,
                investmentAmount: displayInvestment,
                housingAmount: displayHousing
            )
        }
    }
    
    private func categoryData(for year: Int) -> [CategoryDataPoint] {
        let totals: [(Category, Decimal)]
        if excludedCategoryIds.isEmpty {
            totals = store.totalByCategoryForYear(year)
        } else {
            totals = store.filteredTotalByCategoryForYear(year, excluding: excludedCategoryIds)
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
    
    private func yearComparisonDataWithHighlights() -> [YearDataPoint] {
        let investmentId = store.investmentsCategoryId
        let housingId = store.housingCategoryId
        
        return store.availableYears.sorted().map { year in
            let expenses = store.expensesForYear(year)
            let totalAmount = expenses.reduce(Decimal.zero) { $0 + $1.amount }
            
            var investmentAmount: Decimal = 0
            if let investmentId = investmentId {
                investmentAmount = expenses
                    .filter { $0.categoryId == investmentId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            }
            
            var housingAmount: Decimal = 0
            if let housingId = housingId {
                housingAmount = expenses
                    .filter { $0.categoryId == housingId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            }
            
            var displayAmount = totalAmount
            var displayInvestment: Decimal = 0
            var displayHousing: Decimal = 0
            
            if excludeInvestments {
                displayAmount -= investmentAmount
            } else {
                displayInvestment = investmentAmount
            }
            
            if excludeHousing {
                displayAmount -= housingAmount
            } else {
                displayHousing = housingAmount
            }
            
            let projected = year == store.currentYear ? store.filteredProjectedYearTotal(for: year, excluding: excludedCategoryIds) : displayAmount
            
            return YearDataPoint(year: year, amount: displayAmount, projected: projected, investmentAmount: displayInvestment, housingAmount: displayHousing)
        }
    }
    
    private func categoryTrendData(for categoryId: UUID) -> [CategoryYearDataPoint] {
        store.availableYears.sorted().map { year in
            let yearExpenses = store.filteredExpensesForYear(year, excluding: excludedCategoryIds)
            let categoryTotal = yearExpenses
                .filter { $0.categoryId == categoryId }
                .reduce(Decimal.zero) { $0 + $1.amount }
            return CategoryYearDataPoint(year: year, total: categoryTotal)
        }
    }
    
    private func multiCategoryTrendData(for categoryIds: Set<UUID>) -> [MultiCategoryYearDataPoint] {
        let years = store.availableYears.sorted()
        var result: [MultiCategoryYearDataPoint] = []
        
        for categoryId in categoryIds {
            guard let category = store.category(for: categoryId) else { continue }
            for year in years {
                let yearExpenses = store.filteredExpensesForYear(year, excluding: excludedCategoryIds)
                let total = yearExpenses
                    .filter { $0.categoryId == categoryId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
                result.append(MultiCategoryYearDataPoint(year: year, total: total, categoryName: category.name))
            }
        }
        
        return result
    }
    
    private func multiCategoryMonthlyTrendData(for categoryIds: Set<UUID>, year: Int) -> [MultiCategoryMonthDataPoint] {
        var result: [MultiCategoryMonthDataPoint] = []
        let monthSymbols = Calendar.current.shortMonthSymbols
        
        for categoryId in categoryIds {
            guard let category = store.category(for: categoryId) else { continue }
            for month in 1...12 {
                let monthExpenses = store.filteredExpensesForMonth(month, year: year, excluding: excludedCategoryIds)
                let total = monthExpenses
                    .filter { $0.categoryId == categoryId }
                    .reduce(Decimal.zero) { $0 + $1.amount }
                result.append(MultiCategoryMonthDataPoint(
                    month: month,
                    monthName: monthSymbols[month - 1],
                    total: total,
                    categoryName: category.name
                ))
            }
        }
        
        return result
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
    let housingAmount: Decimal
    
    var amountDouble: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
    
    var investmentDouble: Double {
        NSDecimalNumber(decimal: investmentAmount).doubleValue
    }
    
    var housingDouble: Double {
        NSDecimalNumber(decimal: housingAmount).doubleValue
    }
    
    var otherAmount: Decimal {
        amount - investmentAmount - housingAmount
    }
    
    var otherDouble: Double {
        NSDecimalNumber(decimal: otherAmount).doubleValue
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
    let housingAmount: Decimal
    
    var amountDouble: Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
    
    var projectedDouble: Double {
        NSDecimalNumber(decimal: projected).doubleValue
    }
    
    var investmentDouble: Double {
        NSDecimalNumber(decimal: investmentAmount).doubleValue
    }
    
    var housingDouble: Double {
        NSDecimalNumber(decimal: housingAmount).doubleValue
    }
    
    var otherAmount: Decimal {
        amount - investmentAmount - housingAmount
    }
    
    var otherDouble: Double {
        NSDecimalNumber(decimal: otherAmount).doubleValue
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

struct MultiCategoryYearDataPoint: Identifiable {
    let id = UUID()
    let year: Int
    let total: Decimal
    let categoryName: String
    
    var totalDouble: Double {
        NSDecimalNumber(decimal: total).doubleValue
    }
}

struct MultiCategoryMonthDataPoint: Identifiable {
    let id = UUID()
    let month: Int
    let monthName: String
    let total: Decimal
    let categoryName: String
    
    var totalDouble: Double {
        NSDecimalNumber(decimal: total).doubleValue
    }
}

struct NetGainLossDataPoint: Identifiable {
    let id = UUID()
    let year: Int
    let net: Decimal
    let percent: Decimal
    
    var isGain: Bool {
        net >= 0
    }
    
    var percentDouble: Double {
        NSDecimalNumber(decimal: percent).doubleValue
    }
}

#Preview {
    VisualizationView(store: BudgetStore())
}
