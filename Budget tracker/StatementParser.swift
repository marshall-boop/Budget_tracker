//
//  StatementParser.swift
//  Budget tracker
//
//  Created by Marshall Wentworth on 3/15/26.
//

import Foundation
import PDFKit

struct ParsedStatement {
    let date: Date
    let amount: Decimal
}

enum StatementParserError: LocalizedError {
    case cannotOpenPDF
    case cannotExtractText
    case dateNotFound
    case valueNotFound
    case cannotInferYear

    var errorDescription: String? {
        switch self {
        case .cannotOpenPDF: return "Could not open the PDF file."
        case .cannotExtractText: return "Could not extract text from the PDF."
        case .dateNotFound: return "Could not find 'Ending Account Value as of' date in the statement."
        case .valueNotFound: return "Could not find the ending account value amount."
        case .cannotInferYear: return "Could not determine the statement year."
        }
    }
}

enum StatementParser {

    static func parse(url: URL) throws -> ParsedStatement {
        guard let document = PDFDocument(url: url) else {
            throw StatementParserError.cannotOpenPDF
        }

        var fullText = ""
        for i in 0..<document.pageCount {
            guard let page = document.page(at: i), let pageText = page.string else { continue }
            fullText += pageText + "\n"
        }

        guard !fullText.isEmpty else {
            throw StatementParserError.cannotExtractText
        }

        let datePattern = #"Ending Account Value as of (\d{2}/\d{2})"#
        guard let dateRegex = try? NSRegularExpression(pattern: datePattern),
              let dateMatch = dateRegex.firstMatch(in: fullText, range: NSRange(fullText.startIndex..., in: fullText)),
              let dateRange = Range(dateMatch.range(at: 1), in: fullText) else {
            throw StatementParserError.dateNotFound
        }

        let mmdd = String(fullText[dateRange])
        let dateMatchEndIndex = fullText.index(fullText.startIndex, offsetBy: dateMatch.range.upperBound)

        let valuePattern = #"\$([0-9,]+\.\d{2})"#
        let remainingText = String(fullText[dateMatchEndIndex...])
        guard let valueRegex = try? NSRegularExpression(pattern: valuePattern),
              let valueMatch = valueRegex.firstMatch(in: remainingText, range: NSRange(remainingText.startIndex..., in: remainingText)),
              let valueRange = Range(valueMatch.range(at: 1), in: remainingText) else {
            throw StatementParserError.valueNotFound
        }

        let valueString = String(remainingText[valueRange]).replacingOccurrences(of: ",", with: "")
        guard let amount = Decimal(string: valueString) else {
            throw StatementParserError.valueNotFound
        }

        let year = try inferYear(from: fullText, filename: url.lastPathComponent, fileURL: url)

        let components = mmdd.split(separator: "/")
        guard components.count == 2,
              let month = Int(components[0]),
              let day = Int(components[1]) else {
            throw StatementParserError.dateNotFound
        }

        var dateComponents = DateComponents()
        dateComponents.year = year
        dateComponents.month = month
        dateComponents.day = day
        guard let date = Calendar.current.date(from: dateComponents) else {
            throw StatementParserError.dateNotFound
        }

        return ParsedStatement(date: date, amount: amount)
    }

    private static func inferYear(from text: String, filename: String, fileURL: URL) throws -> Int {
        // 1. Look for "Statement Period" with a full date like "December 31, 2025"
        let periodPattern = #"(?:through|ending|to)\s+\w+\s+\d{1,2},?\s+(\d{4})"#
        if let periodRegex = try? NSRegularExpression(pattern: periodPattern, options: .caseInsensitive),
           let match = periodRegex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let yearRange = Range(match.range(at: 1), in: text),
           let year = Int(text[yearRange]) {
            return year
        }

        // 2. Look for any 4-digit year near "Statement Period"
        let statementPeriodPattern = #"Statement Period.*?(\d{4})"#
        if let spRegex = try? NSRegularExpression(pattern: statementPeriodPattern, options: .caseInsensitive),
           let match = spRegex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let yearRange = Range(match.range(at: 1), in: text),
           let year = Int(text[yearRange]) {
            return year
        }

        // 3. Extract year from filename patterns like "20260106-statements-..."
        let filenamePattern = #"(\d{4})\d{4}"#
        if let fnRegex = try? NSRegularExpression(pattern: filenamePattern),
           let match = fnRegex.firstMatch(in: filename, range: NSRange(filename.startIndex..., in: filename)),
           let yearRange = Range(match.range(at: 1), in: filename),
           let year = Int(filename[yearRange]),
           year >= 2000 && year <= 2100 {
            return year
        }

        // 4. Fall back to file modification date
        if let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
           let modDate = attrs[.modificationDate] as? Date {
            return Calendar.current.component(.year, from: modDate)
        }

        throw StatementParserError.cannotInferYear
    }
}
