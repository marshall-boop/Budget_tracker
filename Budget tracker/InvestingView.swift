//
//  InvestingView.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 3/15/26.
//

import SwiftUI
import Charts
import UniformTypeIdentifiers

enum InvestingTab: String, CaseIterable {
    case myData = "My Data"
    case simulation = "Simulation"
}

struct InvestingView: View {
    var store: BudgetStore
    @State private var selectedTab: InvestingTab = .myData
    @State private var showingAddAccount = false
    @State private var accountToEdit: InvestmentAccount?

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $selectedTab) {
                ForEach(InvestingTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding()
            .frame(maxWidth: 400)

            Divider()

            switch selectedTab {
            case .myData:
                MyDataView(store: store, showingAddAccount: $showingAddAccount, accountToEdit: $accountToEdit)
            case .simulation:
                SimulationView(store: store)
            }
        }
        .sheet(isPresented: $showingAddAccount) {
            AddInvestmentAccountView(store: store)
        }
        .sheet(item: $accountToEdit) { account in
            AddInvestmentAccountView(store: store, editingAccount: account)
        }
    }
}

// MARK: - My Data View

private struct MyDataView: View {
    var store: BudgetStore
    @Binding var showingAddAccount: Bool
    @Binding var accountToEdit: InvestmentAccount?
    @State private var showRetirement = false
    @State private var showBrokerage = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if !store.investmentAccounts.isEmpty {
                    portfolioChart
                }

                accountsSection
            }
            .padding()
        }
    }

    private var portfolioChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Portfolio Value Over Time")
                    .font(.headline)
                Spacer()
                Text(formatCurrency(store.totalInvestmentValue))
                    .font(.title2.bold())
            }

            Chart {
                let totalPoints = store.aggregatedInvestmentDataPoints
                ForEach(Array(totalPoints.enumerated()), id: \.offset) { _, point in
                    LineMark(
                        x: .value("Date", point.0),
                        y: .value("Value", point.1),
                        series: .value("Series", "Total")
                    )
                    .interpolationMethod(.monotone)
                    .foregroundStyle(.blue)

                    AreaMark(
                        x: .value("Date", point.0),
                        y: .value("Value", point.1),
                        series: .value("Series", "Total")
                    )
                    .interpolationMethod(.monotone)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.blue.opacity(0.15), .blue.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                }

                if showRetirement {
                    let retirementPoints = store.aggregatedRetirementDataPoints
                    ForEach(Array(retirementPoints.enumerated()), id: \.offset) { _, point in
                        LineMark(
                            x: .value("Date", point.0),
                            y: .value("Value", point.1),
                            series: .value("Series", "401k/IRA")
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(.green)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                }

                if showBrokerage {
                    let brokeragePoints = store.aggregatedBrokerageDataPoints
                    ForEach(Array(brokeragePoints.enumerated()), id: \.offset) { _, point in
                        LineMark(
                            x: .value("Date", point.0),
                            y: .value("Value", point.1),
                            series: .value("Series", "Brokerage")
                        )
                        .interpolationMethod(.monotone)
                        .foregroundStyle(.orange)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .year, count: 1)) { value in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.year())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let decimal = value.as(Decimal.self) {
                            Text(formatCompactCurrency(decimal))
                        }
                    }
                }
            }
            .chartForegroundStyleScale([
                "Total": Color.blue,
                "401k/IRA": Color.green,
                "Brokerage": Color.orange
            ])
            .frame(height: 260)

            HStack(spacing: 16) {
                Toggle(isOn: $showRetirement) {
                    HStack(spacing: 4) {
                        Circle().fill(.green).frame(width: 8, height: 8)
                        Text("401k / IRA")
                            .font(.subheadline)
                    }
                }
                .toggleStyle(.checkbox)
                .disabled(store.retirementAccounts.isEmpty)

                if showRetirement {
                    Text(formatCurrency(store.totalRetirementValue))
                        .font(.subheadline)
                        .foregroundStyle(.green)
                }

                Toggle(isOn: $showBrokerage) {
                    HStack(spacing: 4) {
                        Circle().fill(.orange).frame(width: 8, height: 8)
                        Text("Brokerage / Other")
                            .font(.subheadline)
                    }
                }
                .toggleStyle(.checkbox)
                .disabled(store.brokerageAccounts.isEmpty)

                if showBrokerage {
                    Text(formatCurrency(store.totalBrokerageValue))
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                }

                Spacer()
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var accountsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Accounts")
                    .font(.headline)
                Spacer()
                Button {
                    showingAddAccount = true
                } label: {
                    Label("Add Account", systemImage: "plus")
                }
            }

            if store.investmentAccounts.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 40))
                        .foregroundStyle(.secondary)
                    Text("No investment accounts yet")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Text("Add an account to start tracking your investments.")
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                    Button {
                        showingAddAccount = true
                    } label: {
                        Label("Add Account", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 40)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
            } else {
                ForEach(store.investmentAccounts.sorted { ($0.allDataPoints.last?.amount ?? 0) > ($1.allDataPoints.last?.amount ?? 0) }) { account in
                    AccountCard(store: store, account: account, onEdit: {
                        accountToEdit = account
                    })
                }
            }
        }
    }

    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }

    private func formatCompactCurrency(_ amount: Decimal) -> String {
        let doubleVal = NSDecimalNumber(decimal: amount).doubleValue
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        if abs(doubleVal) >= 1_000_000 {
            formatter.maximumFractionDigits = 1
            return (formatter.string(from: NSNumber(value: doubleVal / 1_000_000)) ?? "$0") + "M"
        } else if abs(doubleVal) >= 1_000 {
            formatter.maximumFractionDigits = 0
            return (formatter.string(from: NSNumber(value: doubleVal / 1_000)) ?? "$0") + "K"
        }
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0"
    }
}

// MARK: - Simulation View

private struct SimulationView: View {
    @Bindable var store: BudgetStore
    @State private var showOverlay = false
    @State private var hoverDate: Date?

    private var currentYear: Int {
        Calendar.current.component(.year, from: Date())
    }

    private var historicalPersonal: [(Date, Double)] {
        var points = store.aggregatedBrokerageDataPoints.map {
            ($0.0, NSDecimalNumber(decimal: $0.1).doubleValue)
        }
        let projStart = Calendar.current.date(from: DateComponents(year: currentYear, month: 1, day: 1))!
        if let lastDate = points.last?.0, lastDate < projStart {
            points.append((projStart, NSDecimalNumber(decimal: store.totalBrokerageValue).doubleValue))
        }
        return points
    }

    private var historicalRetirement: [(Date, Double)] {
        var points = store.aggregatedRetirementDataPoints.map {
            ($0.0, NSDecimalNumber(decimal: $0.1).doubleValue)
        }
        let projStart = Calendar.current.date(from: DateComponents(year: currentYear, month: 1, day: 1))!
        if let lastDate = points.last?.0, lastDate < projStart {
            points.append((projStart, NSDecimalNumber(decimal: store.totalRetirementValue).doubleValue))
        }
        return points
    }

    private var result: SimulationResult {
        SimulationEngine.run(
            personalStartValue: NSDecimalNumber(decimal: store.totalBrokerageValue).doubleValue,
            retirementStartValue: NSDecimalNumber(decimal: store.totalRetirementValue).doubleValue,
            startYear: currentYear,
            inputs: store.simulationInputs
        )
    }

    private var todayDate: Date { Date() }

    private var retirementDate: Date {
        Calendar.current.date(from: DateComponents(year: store.simulationInputs.retirementYear, month: 1, day: 1))!
    }

    private var chartXDomain: ClosedRange<Date> {
        let cal = Calendar.current
        let allDates = historicalPersonal.map(\.0) + historicalRetirement.map(\.0)
        let earliest = allDates.min() ?? cal.date(from: DateComponents(year: currentYear, month: 1, day: 1))!
        let latest = cal.date(from: DateComponents(year: 2085, month: 1, day: 1))!
        return earliest...latest
    }

    private func interpolateValue(in series: [(Date, Double)], at date: Date) -> Double? {
        guard let first = series.first else { return nil }
        let target = date.timeIntervalSince1970
        if target <= first.0.timeIntervalSince1970 { return first.1 }
        var best = first.1
        for point in series {
            if point.0.timeIntervalSince1970 <= target {
                best = point.1
            } else {
                break
            }
        }
        return best
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if showOverlay {
                    overlayChartCard
                } else {
                    chartCard(title: "Personal Investments Projection", historical: historicalPersonal, sp500: result.personalSP500, custom: result.personalCustom)
                    chartCard(title: "Retirement Investments Projection", historical: historicalRetirement, sp500: result.retirementSP500, custom: result.retirementCustom)
                }

                HStack {
                    Toggle("Overlay Charts", isOn: $showOverlay)
                        .toggleStyle(.checkbox)
                    Spacer()
                }

                contributionsSection
                returnsSection
                retirementSection
                stockOptionsSection
                homePurchaseSection
            }
            .padding()
        }
        .onChange(of: store.simulationInputs) { _, _ in
            store.saveSimulationInputs()
        }
    }

    // MARK: Charts

    private func chartCard(title: String, historical: [(Date, Double)], sp500: [(Date, Double)], custom: [(Date, Double)]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if let hoverDate {
                    let year = Calendar.current.component(.year, from: hoverDate)
                    HStack(spacing: 12) {
                        Text(String(year)).font(.subheadline.bold()).monospacedDigit()
                        if let v = interpolateValue(in: sp500, at: hoverDate) {
                            HStack(spacing: 3) {
                                Circle().fill(.green).frame(width: 6, height: 6)
                                Text(formatCompactCurrency(v)).font(.caption).foregroundStyle(.green).monospacedDigit()
                            }
                        }
                        if let v = interpolateValue(in: custom, at: hoverDate) {
                            HStack(spacing: 3) {
                                Circle().fill(.orange).frame(width: 6, height: 6)
                                Text(formatCompactCurrency(v)).font(.caption).foregroundStyle(.orange).monospacedDigit()
                            }
                        }
                    }
                }
            }

            Chart {
                ForEach(Array(historical.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "Historical"))
                        .foregroundStyle(.blue)
                        .interpolationMethod(.monotone)
                }
                ForEach(Array(sp500.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "SP500"))
                        .foregroundStyle(.green)
                        .interpolationMethod(.monotone)
                }
                ForEach(Array(custom.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "Custom"))
                        .foregroundStyle(.orange)
                        .interpolationMethod(.monotone)
                }
                RuleMark(x: .value("Date", todayDate))
                    .foregroundStyle(.gray.opacity(0.5))
                    .lineStyle(StrokeStyle(dash: [5, 5]))
                RuleMark(x: .value("Date", retirementDate))
                    .foregroundStyle(.purple.opacity(0.5))
                    .lineStyle(StrokeStyle(dash: [5, 5]))
                if let hoverDate {
                    RuleMark(x: .value("Date", hoverDate))
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .chartXScale(domain: chartXDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .year, count: 5)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.year())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let v = value.as(Double.self) { Text(formatCompactCurrency(v)) }
                    }
                }
            }
            .frame(height: 300)
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let location):
                                if let plotFrame = proxy.plotFrame {
                                    let plotOrigin = geo[plotFrame].origin
                                    hoverDate = proxy.value(atX: location.x - plotOrigin.x, as: Date.self)
                                }
                            case .ended:
                                hoverDate = nil
                            }
                        }
                }
            }

            chartLegend
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var overlayChartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Combined Investments Projection").font(.headline)
                Spacer()
                if let hoverDate {
                    let year = Calendar.current.component(.year, from: hoverDate)
                    HStack(spacing: 10) {
                        Text(String(year)).font(.subheadline.bold()).monospacedDigit()
                        if let v = interpolateValue(in: result.personalSP500, at: hoverDate) {
                            HStack(spacing: 3) {
                                Circle().fill(.blue.opacity(0.5)).frame(width: 6, height: 6)
                                Text(formatCompactCurrency(v)).font(.caption).foregroundStyle(.blue).monospacedDigit()
                            }
                        }
                        if let v = interpolateValue(in: result.personalCustom, at: hoverDate) {
                            HStack(spacing: 3) {
                                Circle().fill(.orange).frame(width: 6, height: 6)
                                Text(formatCompactCurrency(v)).font(.caption).foregroundStyle(.orange).monospacedDigit()
                            }
                        }
                        if let v = interpolateValue(in: result.retirementSP500, at: hoverDate) {
                            HStack(spacing: 3) {
                                Circle().fill(.green.opacity(0.5)).frame(width: 6, height: 6)
                                Text(formatCompactCurrency(v)).font(.caption).foregroundStyle(.green).monospacedDigit()
                            }
                        }
                        if let v = interpolateValue(in: result.retirementCustom, at: hoverDate) {
                            HStack(spacing: 3) {
                                Circle().fill(.teal).frame(width: 6, height: 6)
                                Text(formatCompactCurrency(v)).font(.caption).foregroundStyle(.teal).monospacedDigit()
                            }
                        }
                    }
                }
            }

            Chart {
                ForEach(Array(historicalPersonal.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "PH"))
                        .foregroundStyle(.blue)
                        .interpolationMethod(.monotone)
                }
                ForEach(Array(result.personalSP500.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "PS"))
                        .foregroundStyle(.blue.opacity(0.5))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(dash: [5, 3]))
                }
                ForEach(Array(result.personalCustom.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "PC"))
                        .foregroundStyle(.orange)
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(dash: [5, 3]))
                }
                ForEach(Array(historicalRetirement.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "RH"))
                        .foregroundStyle(.green)
                        .interpolationMethod(.monotone)
                }
                ForEach(Array(result.retirementSP500.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "RS"))
                        .foregroundStyle(.green.opacity(0.5))
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(dash: [5, 3]))
                }
                ForEach(Array(result.retirementCustom.enumerated()), id: \.offset) { _, pt in
                    LineMark(x: .value("Date", pt.0), y: .value("Value", pt.1), series: .value("S", "RC"))
                        .foregroundStyle(.teal)
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(dash: [5, 3]))
                }
                RuleMark(x: .value("Date", todayDate))
                    .foregroundStyle(.gray.opacity(0.5))
                    .lineStyle(StrokeStyle(dash: [5, 5]))
                RuleMark(x: .value("Date", retirementDate))
                    .foregroundStyle(.purple.opacity(0.5))
                    .lineStyle(StrokeStyle(dash: [5, 5]))
                if let hoverDate {
                    RuleMark(x: .value("Date", hoverDate))
                        .foregroundStyle(.white.opacity(0.3))
                }
            }
            .chartXScale(domain: chartXDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .year, count: 5)) { _ in
                    AxisGridLine()
                    AxisValueLabel(format: .dateTime.year())
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let v = value.as(Double.self) { Text(formatCompactCurrency(v)) }
                    }
                }
            }
            .frame(height: 350)
            .chartOverlay { proxy in
                GeometryReader { geo in
                    Rectangle().fill(.clear).contentShape(Rectangle())
                        .onContinuousHover { phase in
                            switch phase {
                            case .active(let location):
                                if let plotFrame = proxy.plotFrame {
                                    let plotOrigin = geo[plotFrame].origin
                                    hoverDate = proxy.value(atX: location.x - plotOrigin.x, as: Date.self)
                                }
                            case .ended:
                                hoverDate = nil
                            }
                        }
                }
            }

            overlayLegend
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var chartLegend: some View {
        HStack(spacing: 16) {
            legendDot(color: .blue, label: "Historical")
            legendDot(color: .green, label: "S&P 500 (7%)")
            legendDot(color: .orange, label: "Custom (\(formatRate(store.simulationInputs.customReturnRate)))")
            legendLine(color: .gray, label: "Today")
            legendLine(color: .purple, label: "Retirement")
            Spacer()
        }
    }

    private var overlayLegend: some View {
        HStack(spacing: 16) {
            legendDot(color: .blue, label: "Personal")
            legendDot(color: .orange, label: "Personal Custom")
            legendDot(color: .green, label: "Retirement")
            legendDot(color: .teal, label: "Retirement Custom")
            legendLine(color: .gray, label: "Today")
            legendLine(color: .purple, label: "Retirement Year")
            Spacer()
        }
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label).font(.caption)
        }
    }

    private func legendLine(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Rectangle().fill(color.opacity(0.5)).frame(width: 14, height: 2)
            Text(label).font(.caption)
        }
    }

    // MARK: Input Sections

    private var contributionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Contributions").font(.headline)
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Personal Yearly").font(.subheadline).foregroundStyle(.secondary)
                    TextField("", value: $store.simulationInputs.personalYearlyContribution, format: .currency(code: "USD"))
                        .textFieldStyle(.roundedBorder)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("401k Yearly").font(.subheadline).foregroundStyle(.secondary)
                    TextField("", value: $store.simulationInputs.retirementYearlyContribution, format: .currency(code: "USD"))
                        .textFieldStyle(.roundedBorder)
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var returnsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Returns").font(.headline)
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Custom Return Rate").font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        TextField("", value: $store.simulationInputs.customReturnRate, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                        Text("%")
                    }
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Inflation Rate").font(.subheadline).foregroundStyle(.secondary)
                    HStack {
                        TextField("", value: $store.simulationInputs.inflationRate, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 80)
                        Text("%")
                    }
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var retirementSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Retirement").font(.headline)
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Year of Retirement").font(.subheadline).foregroundStyle(.secondary)
                    TextField("", value: $store.simulationInputs.retirementYear, format: .number.grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 100)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Yearly Expenses in Retirement").font(.subheadline).foregroundStyle(.secondary)
                    TextField("", value: $store.simulationInputs.yearlyRetirementExpenses, format: .currency(code: "USD"))
                        .textFieldStyle(.roundedBorder)
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var stockOptionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Stock Options").font(.headline)
                Spacer()
                Button {
                    store.simulationInputs.stockOptionGrants.append(StockOptionGrant())
                } label: {
                    Label("Add Grant", systemImage: "plus")
                }
            }

            ForEach($store.simulationInputs.stockOptionGrants) { $grant in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        TextField("Grant Name", text: $grant.name)
                            .textFieldStyle(.roundedBorder)
                            .font(.headline)
                        Spacer()
                        Button {
                            store.simulationInputs.stockOptionGrants.removeAll { $0.id == grant.id }
                        } label: {
                            Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading) {
                            Text("Quantity").font(.caption).foregroundStyle(.secondary)
                            TextField("", value: $grant.quantity, format: .number)
                                .textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading) {
                            Text("Strike Price").font(.caption).foregroundStyle(.secondary)
                            TextField("", value: $grant.strikePrice, format: .currency(code: "USD"))
                                .textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading) {
                            Text("FMV").font(.caption).foregroundStyle(.secondary)
                            TextField("", value: $grant.fmv, format: .currency(code: "USD"))
                                .textFieldStyle(.roundedBorder)
                        }
                        VStack(alignment: .leading) {
                            Text("Tax Rate").font(.caption).foregroundStyle(.secondary)
                            HStack(spacing: 2) {
                                TextField("", value: $grant.taxRate, format: .number)
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 60)
                                Text("%").font(.caption)
                            }
                        }
                        VStack(alignment: .leading) {
                            Text("Net Value").font(.caption).foregroundStyle(.secondary)
                            let netValue = Double(grant.quantity) * max(0, grant.fmv - grant.strikePrice) * (1.0 - grant.taxRate / 100.0)
                            Text(netValue, format: .currency(code: "USD"))
                                .font(.caption.bold())
                                .foregroundStyle(.green)
                                .padding(.vertical, 4)
                        }
                    }

                    HStack(spacing: 12) {
                        VStack(alignment: .leading) {
                            Text("Sale Year").font(.caption).foregroundStyle(.secondary)
                            TextField("", value: $grant.saleYear, format: .number.grouping(.never))
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 80)
                        }
                        VStack(alignment: .leading) {
                            Text("Vest Start Year").font(.caption).foregroundStyle(.secondary)
                            TextField("", value: $grant.vestingStartYear, format: .number.grouping(.never))
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 80)
                        }
                        VStack(alignment: .leading) {
                            Text("Vest Duration (years)").font(.caption).foregroundStyle(.secondary)
                            TextField("", value: $grant.vestingYears, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 80)
                        }
                        Spacer()
                    }
                }
                .padding()
                .background(Color(nsColor: .windowBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    private var homePurchaseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Home Purchase").font(.headline)
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Purchase Value").font(.subheadline).foregroundStyle(.secondary)
                    TextField("", value: $store.simulationInputs.homePurchaseValue, format: .currency(code: "USD"))
                        .textFieldStyle(.roundedBorder)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Purchase Year").font(.subheadline).foregroundStyle(.secondary)
                    TextField("", value: $store.simulationInputs.homePurchaseYear, format: .number.grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 100)
                }
            }
        }
        .padding()
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }

    // MARK: Helpers

    private func formatRate(_ rate: Double) -> String {
        String(format: "%.1f%%", rate)
    }

    private func formatCompactCurrency(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        formatter.maximumFractionDigits = 0
        if abs(value) >= 1_000_000 {
            formatter.maximumFractionDigits = 1
            return (formatter.string(from: NSNumber(value: value / 1_000_000)) ?? "$0") + "M"
        } else if abs(value) >= 1_000 {
            formatter.maximumFractionDigits = 0
            return (formatter.string(from: NSNumber(value: value / 1_000)) ?? "$0") + "K"
        }
        return formatter.string(from: NSNumber(value: value)) ?? "$0"
    }
}

// MARK: - Account Card

private struct AccountCard: View {
    var store: BudgetStore
    let account: InvestmentAccount
    let onEdit: () -> Void
    @State private var isExpanded = false
    @State private var isHovering = false
    @State private var isDropTargeted = false
    @State private var parsedStatement: ParsedStatement?

    private var statementBorderColor: Color? {
        guard let status = account.isStatementCurrent else { return nil }
        return status ? Color.green.opacity(0.45) : Color.red.opacity(0.5)
    }
    @State private var showingConfirmation = false
    @State private var dropError: String?
    @State private var showingDropError = false

    private var latestValue: Decimal {
        account.allDataPoints.last?.amount ?? account.startingAmount
    }

    private var totalChange: Decimal {
        latestValue - account.startingAmount
    }

    private var percentChange: Double {
        guard account.startingAmount > 0 else { return 0 }
        return NSDecimalNumber(decimal: totalChange / account.startingAmount * 100).doubleValue
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            headerButton
            
            if isExpanded {
                expandedContent
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isDropTargeted ? Color.accentColor : (statementBorderColor ?? .clear), lineWidth: 1.5)
        )
        .shadow(color: isDropTargeted ? Color.accentColor.opacity(0.3) : .black.opacity(0.1),
                radius: isDropTargeted ? 6 : 2, x: 0, y: isDropTargeted ? 0 : 1)
        .onDrop(of: [UTType.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers)
        }
        .alert("Import Statement",
               isPresented: $showingConfirmation,
               presenting: parsedStatement) { statement in
            Button("Add Snapshot") {
                let snapshot = AccountSnapshot(date: statement.date, amount: statement.amount)
                store.addSnapshot(to: account.id, snapshot: snapshot)
            }
            Button("Cancel", role: .cancel) {}
        } message: { statement in
            let dateStr = statement.date.formatted(.dateTime.month(.wide).day().year())
            let valueStr = formatCurrency(statement.amount)
            Text("Date: \(dateStr)\nEnding Value: \(valueStr)")
        }
        .alert("Import Error", isPresented: $showingDropError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(dropError ?? "An unknown error occurred.")
        }
    }
    
    private var headerButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        } label: {
            HStack {
                accountInfo
                Spacer()
                valueInfo
                chevron
            }
            .padding()
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private var accountInfo: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(account.name)
                    .font(.headline)
                if account.isRetirement {
                    Text("401k/IRA")
                        .font(.caption2.weight(.medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(.green.opacity(0.15))
                        .foregroundStyle(.green)
                        .clipShape(Capsule())
                }
            }
            Text("Started \(account.startDate, format: .dateTime.month(.wide).year())")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }
    
    private var valueInfo: some View {
        VStack(alignment: .trailing, spacing: 4) {
            Text(formatCurrency(latestValue))
                .font(.headline)

            HStack(spacing: 4) {
                Image(systemName: totalChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2)
                Text("\(formatCurrency(abs(totalChange))) (\(String(format: "%.1f", abs(percentChange)))%)")
                    .font(.caption)
            }
            .foregroundStyle(totalChange >= 0 ? .green : .red)
        }
    }
    
    private var chevron: some View {
        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
            .foregroundStyle(.secondary)
            .font(.caption)
            .padding(.leading, 4)
    }
    
    @ViewBuilder
    private var expandedContent: some View {
        Divider()

        if account.allDataPoints.count >= 2 {
            accountChart
        }

        historySection

        Divider()

        actionButtons
    }
    
    private var accountChart: some View {
        Chart {
            ForEach(account.allDataPoints) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Value", point.amount)
                )
                .interpolationMethod(.monotone)

                PointMark(
                    x: .value("Date", point.date),
                    y: .value("Value", point.amount)
                )
                .symbolSize(30)
            }
        }
        .frame(height: 150)
        .padding()
    }
    
    private var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("History")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            ForEach(account.allDataPoints) { point in
                HStack {
                    Text(point.date, format: .dateTime.month(.abbreviated).day().year())
                        .font(.subheadline)
                    Spacer()
                    Text(formatCurrency(point.amount))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
    }
    
    private var actionButtons: some View {
        HStack {
            Button("Edit Account") { onEdit() }
            Spacer()
            Button("Delete", role: .destructive) {
                store.deleteInvestmentAccount(account)
            }
            .foregroundStyle(.red)
        }
        .padding()
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first else { return false }

        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { data, _ in
            guard let urlData = data as? Data,
                  let url = URL(dataRepresentation: urlData, relativeTo: nil),
                  url.pathExtension.lowercased() == "pdf" else {
                DispatchQueue.main.async {
                    dropError = "Please drop a PDF file."
                    showingDropError = true
                }
                return
            }

            do {
                let result = try StatementParser.parse(url: url)
                DispatchQueue.main.async {
                    parsedStatement = result
                    showingConfirmation = true
                }
            } catch {
                DispatchQueue.main.async {
                    dropError = error.localizedDescription
                    showingDropError = true
                }
            }
        }
        return true
    }

    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }
}

// MARK: - Add / Edit Investment Account

struct AddInvestmentAccountView: View {
    var store: BudgetStore
    var editingAccount: InvestmentAccount?

    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var startDate = Date()
    @State private var startingAmountText = ""
    @State private var isRetirement = false
    @State private var hasStatementSchedule = false
    @State private var scheduleFrequency: StatementSchedule.Frequency = .monthly
    @State private var scheduleUseLastDay = true
    @State private var scheduleSpecificDay = 1
    @State private var scheduleStartMonth = 1
    @State private var snapshots: [AccountSnapshot] = []

    @State private var newSnapshotDate = Date()
    @State private var newSnapshotAmountText = ""

    private var isEditing: Bool { editingAccount != nil }

    var body: some View {
        VStack(spacing: 0) {
            header

            Divider()

            Form {
                Section("Account Details") {
                    TextField("Account Name", text: $name)
                    DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                    TextField("Starting Amount", text: $startingAmountText)
                    Toggle("401k / IRA", isOn: $isRetirement)
                    Toggle("Statement Due Date", isOn: $hasStatementSchedule)
                    if hasStatementSchedule {
                        Picker("Frequency", selection: $scheduleFrequency) {
                            ForEach(StatementSchedule.Frequency.allCases, id: \.self) { freq in
                                Text(freq.label).tag(freq)
                            }
                        }
                        Toggle("Last Day of Month", isOn: $scheduleUseLastDay)
                        if !scheduleUseLastDay {
                            Picker("Day of Month", selection: $scheduleSpecificDay) {
                                ForEach(1...28, id: \.self) { day in
                                    Text("\(day)").tag(day)
                                }
                            }
                        }
                        if scheduleFrequency != .monthly {
                            Picker("Months", selection: $scheduleStartMonth) {
                                ForEach(1...scheduleFrequency.rawValue, id: \.self) { start in
                                    Text(StatementSchedule.cycleLabel(frequency: scheduleFrequency, startMonth: start))
                                        .tag(start)
                                }
                            }
                        }
                    }
                }

                Section {
                    ForEach(snapshots) { snapshot in
                        HStack {
                            Text(snapshot.date, format: .dateTime.month(.abbreviated).day().year())
                            Spacer()
                            Text(formatCurrency(snapshot.amount))
                                .foregroundStyle(.secondary)
                            Button {
                                snapshots.removeAll { $0.id == snapshot.id }
                            } label: {
                                Image(systemName: "minus.circle.fill")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.borderless)
                        }
                    }

                    HStack {
                        DatePicker("", selection: $newSnapshotDate, displayedComponents: .date)
                            .labelsHidden()
                        TextField("Amount", text: $newSnapshotAmountText)
                            .frame(width: 120)
                        Button {
                            addSnapshot()
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(.green)
                        }
                        .buttonStyle(.borderless)
                        .disabled(Decimal(string: newSnapshotAmountText) == nil)
                    }
                } header: {
                    Text("Snapshots in Time")
                }
            }
            .formStyle(.grouped)
            .frame(minHeight: 300)
            .onChange(of: scheduleFrequency) { _, newFreq in
                if newFreq == .monthly {
                    scheduleStartMonth = 1
                } else if scheduleStartMonth > newFreq.rawValue {
                    scheduleStartMonth = ((scheduleStartMonth - 1) % newFreq.rawValue) + 1
                }
            }
        }
        .frame(minWidth: 500, minHeight: 450)
        .onAppear {
            if let account = editingAccount {
                name = account.name
                startDate = account.startDate
                startingAmountText = "\(account.startingAmount)"
                isRetirement = account.isRetirement
                if let schedule = account.statementSchedule {
                    hasStatementSchedule = true
                    scheduleFrequency = schedule.frequency
                    scheduleUseLastDay = schedule.useLastDay
                    scheduleSpecificDay = schedule.specificDay
                    scheduleStartMonth = schedule.startMonth
                }
                snapshots = account.snapshots.sorted { $0.date < $1.date }
            }
        }
    }

    private var header: some View {
        HStack {
            Button("Cancel") { dismiss() }
            Spacer()
            Text(isEditing ? "Edit Account" : "New Investment Account")
                .font(.headline)
            Spacer()
            Button(isEditing ? "Save" : "Add") { save() }
                .buttonStyle(.borderedProminent)
                .disabled(name.isEmpty || Decimal(string: startingAmountText) == nil)
        }
        .padding()
    }

    private func addSnapshot() {
        guard let amount = Decimal(string: newSnapshotAmountText) else { return }
        let snapshot = AccountSnapshot(date: newSnapshotDate, amount: amount)
        snapshots.append(snapshot)
        snapshots.sort { $0.date < $1.date }
        newSnapshotAmountText = ""
    }

    private var builtSchedule: StatementSchedule? {
        guard hasStatementSchedule else { return nil }
        return StatementSchedule(
            frequency: scheduleFrequency,
            useLastDay: scheduleUseLastDay,
            specificDay: scheduleSpecificDay,
            startMonth: scheduleFrequency == .monthly ? 1 : scheduleStartMonth
        )
    }

    private func save() {
        guard let startingAmount = Decimal(string: startingAmountText) else { return }

        if let existing = editingAccount {
            var updated = existing
            updated.name = name
            updated.startDate = startDate
            updated.startingAmount = startingAmount
            updated.isRetirement = isRetirement
            updated.statementSchedule = builtSchedule
            updated.snapshots = snapshots
            store.updateInvestmentAccount(updated)
        } else {
            let account = InvestmentAccount(
                name: name,
                startDate: startDate,
                startingAmount: startingAmount,
                snapshots: snapshots,
                isRetirement: isRetirement,
                statementSchedule: builtSchedule
            )
            store.addInvestmentAccount(account)
        }

        dismiss()
    }

    private func formatCurrency(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "USD"
        return formatter.string(from: amount as NSDecimalNumber) ?? "$0.00"
    }
}
