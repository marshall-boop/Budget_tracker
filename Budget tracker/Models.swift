//
//  Models.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 2/23/26.
//

import Foundation

struct Category: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    
    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}

struct Expense: Identifiable, Codable {
    let id: UUID
    var amount: Decimal
    var categoryId: UUID
    var month: Int
    var year: Int
    var note: String
    var dateCreated: Date
    
    init(id: UUID = UUID(), amount: Decimal, categoryId: UUID, month: Int, year: Int, note: String = "", dateCreated: Date = Date()) {
        self.id = id
        self.amount = amount
        self.categoryId = categoryId
        self.month = month
        self.year = year
        self.note = note
        self.dateCreated = dateCreated
    }
}

extension Expense {
    var monthYear: String {
        let monthName = Calendar.current.monthSymbols[month - 1]
        return "\(monthName) \(year)"
    }
}
