//
//  GroceryItem.swift
//  IceBox
//
//  A grocery record is ordinary app state. Dates the user leaves blank stay
//  unknown. Nothing here asks a model to fill them in.
//

import Foundation
import SwiftData

@Model
final class GroceryItem {
    var name: String
    var quantity: Double
    var unit: String
    var purchaseDate: Date?
    var packageDate: Date?
    var useSoon: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        name: String,
        quantity: Double,
        unit: String,
        purchaseDate: Date?,
        packageDate: Date?,
        useSoon: Bool,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.name = name
        self.quantity = quantity
        self.unit = unit
        self.purchaseDate = purchaseDate
        self.packageDate = packageDate
        self.useSoon = useSoon
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    /// User-marked use-soon, or a package date that is already past or due within 3 days.
    /// A missing date is not treated as urgent.
    var needsAttention: Bool {
        if useSoon {
            return true
        }
        guard let packageDate else {
            return false
        }
        let horizon = Calendar.current.date(byAdding: .day, value: 3, to: .now) ?? .now
        return packageDate <= horizon
    }

    var quantityLabel: String {
        let number = quantity.rounded() == quantity
            ? String(Int(quantity))
            : quantity.formatted(.number.precision(.fractionLength(1)))
        return "\(number) \(unit)"
    }

    var dateLabel: String {
        let formatter = GroceryItem.dateFormatter
        switch (purchaseDate, packageDate) {
        case let (_, package?):
            let bought = purchaseDate.map { " · bought \(formatter.string(from: $0))" } ?? ""
            return "Use by \(formatter.string(from: package))\(bought)"
        case let (purchase?, nil):
            return "Bought \(formatter.string(from: purchase)) · no package date"
        case (nil, nil):
            return "No date recorded"
        }
    }

    static let units = [
        "count", "bag", "bunch", "box", "carton", "can",
        "jar", "bottle", "container", "lb", "oz", "gallon"
    ]

    static let attentionWindowDays = 3

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter
    }()
}

enum FridgeSections {
    static func needsAttention(_ items: [GroceryItem]) -> [GroceryItem] {
        sort(items.filter(\.needsAttention))
    }

    static func rest(_ items: [GroceryItem]) -> [GroceryItem] {
        sort(items.filter { !$0.needsAttention })
    }

    /// Use-soon first, then the earliest package date. Undated items sort by name.
    static func sort(_ items: [GroceryItem]) -> [GroceryItem] {
        items.sorted { lhs, rhs in
            if lhs.useSoon != rhs.useSoon {
                return lhs.useSoon && !rhs.useSoon
            }
            switch (lhs.packageDate, rhs.packageDate) {
            case let (left?, right?) where left != right:
                return left < right
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }
}
