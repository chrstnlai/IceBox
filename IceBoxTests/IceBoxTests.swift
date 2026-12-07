//
//  IceBoxTests.swift
//  IceBoxTests
//

import SwiftData
import XCTest
@testable import IceBox

final class IceBoxTests: XCTestCase {
    func testShareLinkRoundTripKeepsItemsAndCode() throws {
        let household = Household(fridgeName: "The Lai House Fridge", memberName: "Christine", shareCode: "G7SGGM")
        let milk = GroceryItem(
            name: "Milk",
            quantity: 1,
            unit: "carton",
            purchaseDate: nil,
            packageDate: ISO8601DateFormatter().date(from: "2026-12-08T00:00:00Z"),
            useSoon: true
        )
        let snapshot = FridgeSnapshot(household: household, items: [milk])
        let decoded = try XCTUnwrap(FridgeJoin.snapshot(from: snapshot.link))

        XCTAssertEqual(decoded.code, "G7SGGM")
        XCTAssertEqual(decoded.fridgeName, "The Lai House Fridge")
        XCTAssertEqual(decoded.items.count, 1)
        XCTAssertEqual(decoded.items[0].name, "Milk")
        XCTAssertEqual(decoded.items[0].useSoon, true)
        XCTAssertEqual(decoded.items[0].packageDate, milk.packageDate)
    }

    func testJoinMessageCanBePastedWhole() throws {
        let household = Household(fridgeName: "The Lai House Fridge", memberName: "Christine", shareCode: "G7SGGM")
        let snapshot = FridgeSnapshot(household: household, items: [])
        let parsed = FridgeJoin.parse(snapshot.shareMessage)

        XCTAssertEqual(parsed.code, "G7SGGM")
        XCTAssertEqual(parsed.snapshot?.fridgeName, "The Lai House Fridge")
    }

    @MainActor
    func testMergeAddsNewItemsAndDoesNotDoubleExistingFood() throws {
        let container = try ModelContainer(
            for: GroceryItem.self, Household.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let local = GroceryItem(
            name: "Milk",
            quantity: 1,
            unit: "carton",
            purchaseDate: nil,
            packageDate: nil,
            useSoon: false
        )
        context.insert(local)
        let household = Household(fridgeName: "My Fridge", memberName: "", shareCode: "AAAAAA")
        context.insert(household)

        let incoming = FridgeSnapshot(
            code: "G7SGGM",
            fridgeName: "The Lai House Fridge",
            memberName: "Roommate",
            items: [
                SharedGrocery(name: "Milk", quantity: 3, unit: "carton", purchaseDate: nil, packageDate: nil, useSoon: true),
                SharedGrocery(name: "Mango", quantity: 2, unit: "count", purchaseDate: nil, packageDate: nil, useSoon: false)
            ]
        )

        let message = FridgeMerger.merge(incoming, into: context, items: [local], household: household)
        let saved = try context.fetch(FetchDescriptor<GroceryItem>())

        XCTAssertEqual(saved.count, 2)
        XCTAssertEqual(local.quantity, 3)
        XCTAssertTrue(local.useSoon)
        XCTAssertEqual(household.shareCode, "G7SGGM")
        XCTAssertEqual(household.fridgeName, "The Lai House Fridge")
        XCTAssertTrue(message.contains("Added 1"))
    }
}
