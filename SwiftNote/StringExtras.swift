//
//  StringExtras.swift
//  SwiftNote — two tiny String helpers. Foundation only, so the logic tests can compile it too.
//

import Foundation

extension String {
    var wordCountValue: Int { split(whereSeparator: { $0.isWhitespace }).count }
    func trimmed() -> String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
