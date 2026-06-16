//
//  AnalyticsView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import SwiftUI

struct AnalyticsView: View {
    var store: BudgetStore
    
    @State private var excludeInvestments: Bool = false
    @State private var excludeHousing: Bool = false
    
    private var currentYear: Int { store.currentYear }
    private var currentMonth: Int { store.currentMonth }
    
    private var previousYears: [Int] {
        store.availableYears.filter { $0 < currentYear }.sorted(by: >)
    }
    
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
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                headerSection
                filterSection
                currentYearSummary
                projectionCard
                yearComparisonSection
                monthlyBreakdownSection
            }
            .padding()
        }
        .frame(minWidth: 600)
    }
    
    private var headerSection: some View {
        VStack(spacing: 4) {
            Text("Analytics")
                .font(.largeTitle.bold())
            Text("Year-over-year spending analysis")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.bottom)
    }
    
    private var filterSection: some View {
        HStack {
            Spacer()
            
            Toggle(isOn: $excludeInvestments) {
                Label("Exclude Investments", systemImage: "chart.line.downtrend.xyaxis")
            }
            .toggleStyle(.checkbox)
            .help("Remove the Investments category from all calculations")
            
            Toggle(isOn: $excludeHousing) {
                Label("Exclude Housing Costs", systemImage: "house")
            }
            .toggleStyle(.checkbox)
            .help("Remove the Rent and Recurring Home Expenses category from all calculations")
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private var currentYearSummary: some View {
        VStack(spacing: 16) {
            Text("\(String(currentYear)) Summary")
                .font(.headline)
            
            HStack(spacing: 32) {
                StatCard(
                    title: "Spent So Far",
                    value: formatCurrency(store.filteredTotalForYear(currentYear, excluding: excludedCategoryIds)),
                    subtitle: "Through \(monthName(currentMonth))",
                    color: .blue
                )
                
                StatCard(
                    title: "Monthly Average",
                    value: formatCurrency(store.filteredSpendingRate(for: currentYear, excluding: excludedCategoryIds)),
                    subtitle: "Per month this year",
                    color: .green
                )
                
                StatCard(
                    title: "Months Tracked",
                    value: "\(currentMonth)",
                    subtitle: "of 12 months",
                    color: .orange
                )
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var projectionCard: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.title2)
                    .foregroundStyle(.purple)
                
                Text("Year-End Projection")
                    .font(.headline)
                
                Spacer()
            }
            
            HStack(alignment: .top, spacing: 40) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Projected Total for \(String(currentYear))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Text(formatCurrency(store.filteredProjectedYearTotal(for: currentYear, excluding: excludedCategoryIds)))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundStyle(.purple)
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Based on spending rate of")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    Text("\(formatCurrency(store.filteredSpendingRate(for: currentYear, excluding: excludedCategoryIds))) / month")
                        .font(.title2.weight(.semibold))
                }
                
                Spacer()
                
                projectionComparison
            }
            
            Text("Projection calculated using average monthly spending through \(monthName(currentMonth)) \(String(currentYear))")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    @ViewBuilder
    private var projectionComparison: some View {
        if let lastYear = previousYears.first {
            let lastYearTotal = store.filteredTotalForYear(lastYear, excluding: excludedCategoryIds)
            let projected = store.filteredProjectedYearTotal(for: currentYear, excluding: excludedCategoryIds)
            let difference = projected - lastYearTotal
            let percentChange = lastYearTotal > 0 ? (difference / lastYearTotal) * 100 : 0
            
            VStack(alignment: .trailing, spacing: 8) {
                Text("vs \(String(lastYear)) Total")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                HStack(spacing: 4) {
                    Image(systemName: difference >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .foregroundStyle(difference >= 0 ? .red : .green)
                    
                    Text("\(formatPercent(abs(percentChange)))")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(difference >= 0 ? .red : .green)
                }
                
                Text(difference >= 0 ? "higher" : "lower")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
    
    private var yearComparisonSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Year Comparison")
                .font(.headline)
            
            if previousYears.isEmpty {
                Text("No previous years to compare. Add expenses from previous years to see comparisons.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding()
            } else {
                VStack(spacing: 12) {
                    YearComparisonRow(
                        year: currentYear,
                        total: store.filteredTotalForYear(currentYear, excluding: excludedCategoryIds),
                        projected: store.filteredProjectedYearTotal(for: currentYear, excluding: excludedCategoryIds),
                        isCurrentYear: true,
                        maxTotal: maxYearTotal,
                        salary: store.postTaxSalary(for: currentYear)
                    )
                    
                    ForEach(previousYears, id: \.self) { year in
                        YearComparisonRow(
                            year: year,
                            total: store.filteredTotalForYear(year, excluding: excludedCategoryIds),
                            projected: nil,
                            isCurrentYear: false,
                            maxTotal: maxYearTotal,
                            salary: store.postTaxSalary(for: year)
                        )
                    }
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private var maxYearTotal: Decimal {
        let allTotals = store.availableYears.map { year -> Decimal in
            if year == currentYear {
                return store.filteredProjectedYearTotal(for: year, excluding: excludedCategoryIds)
            }
            return store.filteredTotalForYear(year, excluding: excludedCategoryIds)
        }
        return allTotals.max() ?? 1
    }
    
    private var monthlyBreakdownSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Monthly Comparison")
                .font(.headline)
            
            let currentYearMonthly = store.filteredMonthlyTotals(for: currentYear, excluding: excludedCategoryIds)
            let comparisonYear = previousYears.first
            let comparisonMonthly = comparisonYear.map { store.filteredMonthlyTotals(for: $0, excluding: excludedCategoryIds) }
            
            LazyVGrid(columns: [
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible()),
                GridItem(.flexible())
            ], spacing: 12) {
                ForEach(1...12, id: \.self) { month in
                    MonthComparisonCell(
                        month: month,
                        currentYearValue: currentYearMonthly[month] ?? 0,
                        previousYearValue: comparisonMonthly?[month],
                        currentYear: currentYear,
                        comparisonYear: comparisonYear,
                        isCurrentOrPastMonth: month <= currentMonth
                    )
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
    
    private func monthName(_ month: Int) -> String {
        Calendar.current.monthSymbols[month - 1]
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0"
    }
    
    private func formatPercent(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 1
        formatter.multiplier = 1
        return formatter.string(from: value as NSDecimalNumber) ?? "0%"
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(color)
            
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(color.opacity(0.1))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

struct YearComparisonRow: View {
    let year: Int
    let total: Decimal
    let projected: Decimal?
    let isCurrentYear: Bool
    let maxTotal: Decimal
    var salary: Decimal? = nil
    
    private var barWidth: CGFloat {
        let displayTotal = projected ?? total
        guard maxTotal > 0 else { return 0 }
        return CGFloat(truncating: (displayTotal / maxTotal) as NSDecimalNumber)
    }

    private var salaryTickPosition: CGFloat? {
        guard let salary = salary, maxTotal > 0 else { return nil }
        return CGFloat(truncating: (salary / maxTotal) as NSDecimalNumber)
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(String(year))
                    .font(.subheadline.weight(.medium))
                    .frame(width: 50, alignment: .leading)
                
                if isCurrentYear {
                    Text("(current)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()

                if let salary = salary {
                    HStack(spacing: 3) {
                        Image(systemName: "dollarsign.circle.fill")
                            .font(.caption2)
                            .foregroundStyle(.green)
                        Text("Take-home: \(formatCurrency(salary))")
                            .font(.caption)
                            .foregroundStyle(.green)
                    }
                }
                
                if let projected = projected, isCurrentYear {
                    Text("\(formatCurrency(total)) spent")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    
                    Text("→ \(formatCurrency(projected)) projected")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.purple)
                } else {
                    Text(formatCurrency(total))
                        .font(.subheadline.weight(.semibold))
                }
            }
            
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 8)
                    
                    if isCurrentYear, let projected = projected {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.purple.opacity(0.3))
                            .frame(width: geometry.size.width * barWidth, height: 8)
                        
                        let actualWidth = maxTotal > 0 ? CGFloat(truncating: (total / maxTotal) as NSDecimalNumber) : 0
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.purple)
                            .frame(width: geometry.size.width * actualWidth, height: 8)
                    } else {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.blue)
                            .frame(width: geometry.size.width * barWidth, height: 8)
                    }

                    if let tickPos = salaryTickPosition {
                        let xOffset = min(geometry.size.width * tickPos, geometry.size.width)
                        Rectangle()
                            .fill(Color.green)
                            .frame(width: 2, height: 16)
                            .offset(x: xOffset - 1)
                    }
                }
            }
            .frame(height: 16)
        }
        .padding(.vertical, 4)
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0"
    }
}

struct MonthComparisonCell: View {
    let month: Int
    let currentYearValue: Decimal
    let previousYearValue: Decimal?
    let currentYear: Int
    let comparisonYear: Int?
    let isCurrentOrPastMonth: Bool
    
    private var monthAbbrev: String {
        let symbols = Calendar.current.shortMonthSymbols
        return symbols[month - 1]
    }
    
    private var difference: Decimal? {
        guard let previous = previousYearValue, previous > 0 else { return nil }
        return ((currentYearValue - previous) / previous) * 100
    }
    
    var body: some View {
        VStack(spacing: 4) {
            Text(monthAbbrev)
                .font(.caption.weight(.medium))
                .foregroundStyle(isCurrentOrPastMonth ? .primary : .tertiary)
            
            Text(formatCurrency(currentYearValue))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isCurrentOrPastMonth ? .primary : .tertiary)
            
            if let diff = difference, isCurrentOrPastMonth {
                HStack(spacing: 2) {
                    Image(systemName: diff >= 0 ? "arrow.up" : "arrow.down")
                        .font(.system(size: 8))
                    Text(formatPercent(abs(diff)))
                        .font(.system(size: 10))
                }
                .foregroundStyle(diff >= 0 ? .red : .green)
            } else if let previous = previousYearValue, isCurrentOrPastMonth {
                Text(formatCurrency(previous))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            } else {
                Text(" ")
                    .font(.caption2)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(isCurrentOrPastMonth ? Color(nsColor: .controlBackgroundColor) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.gray.opacity(0.2), lineWidth: 1)
        )
    }
    
    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0"
    }
    
    private func formatPercent(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return "\(formatter.string(from: value as NSDecimalNumber) ?? "0")%"
    }
}

#Preview {
    AnalyticsView(store: BudgetStore())
}
