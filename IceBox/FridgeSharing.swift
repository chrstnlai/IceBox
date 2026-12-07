//
//  FridgeSharing.swift
//  IceBox
//
//  A 6-letter code identifies the household. The share link also carries a
//  snapshot of the fridge, so a roommate can merge items by opening the link
//  even before iCloud is turned on. Sync to iCloud publishes that same
//  snapshot under the code for join-by-code.
//

import CloudKit
import Foundation
import SwiftData

struct SharedGrocery: Codable, Equatable {
    var name: String
    var quantity: Double
    var unit: String
    var purchaseDate: Date?
    var packageDate: Date?
    var useSoon: Bool
}

struct FridgeSnapshot: Codable, Equatable {
    var code: String
    var fridgeName: String
    var memberName: String
    var items: [SharedGrocery]

    init(code: String, fridgeName: String, memberName: String, items: [SharedGrocery]) {
        self.code = code
        self.fridgeName = fridgeName
        self.memberName = memberName
        self.items = items
    }

    init(household: Household, items: [GroceryItem]) {
        code = household.shareCode
        fridgeName = household.fridgeName
        memberName = household.memberName
        self.items = items.map { item in
            SharedGrocery(
                name: item.name,
                quantity: item.quantity,
                unit: item.unit,
                purchaseDate: item.purchaseDate,
                packageDate: item.packageDate,
                useSoon: item.useSoon
            )
        }
    }

    var shareMessage: String {
        """
        Join \(fridgeName) on Ice Box.
        Share code: \(code)
        \(link.absoluteString)
        """
    }

    var link: URL {
        var components = URLComponents()
        components.scheme = "icebox"
        components.host = "join"
        components.queryItems = [
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "d", value: encodedPayload())
        ]
        return components.url ?? URL(string: "icebox://join")!
    }

    func encodedPayload() -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        let data = (try? encoder.encode(self)) ?? Data()
        return data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func decode(_ payload: String) -> FridgeSnapshot? {
        var base64 = payload
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: base64) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(FridgeSnapshot.self, from: data)
    }
}

enum ShareCode {
    static let length = 6
    private static let alphabet = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    static func make() -> String {
        String((0..<length).compactMap { _ in alphabet.randomElement() })
    }

    static func normalize(_ raw: String) -> String? {
        let code = raw.uppercased().filter { $0.isLetter || $0.isNumber }
        guard code.count == length else {
            return nil
        }
        return code
    }
}

enum FridgeJoin {
    /// Accepts a 6-letter code, a bare Ice Box link, or the whole share message.
    static func parse(_ raw: String) -> (code: String?, snapshot: FridgeSnapshot?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let snapshot = snapshot(in: trimmed) {
            return (snapshot.code, snapshot)
        }
        return (ShareCode.normalize(trimmed), nil)
    }

    static func snapshot(from url: URL) -> FridgeSnapshot? {
        guard url.scheme?.lowercased() == "icebox" else {
            return nil
        }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let payload = components.queryItems?.first(where: { $0.name == "d" })?.value else {
            return nil
        }
        return FridgeSnapshot.decode(payload)
    }

    static func code(from url: URL) -> String? {
        if let snapshot = snapshot(from: url) {
            return snapshot.code
        }
        guard url.scheme?.lowercased() == "icebox" else {
            return nil
        }
        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let queryCode = components.queryItems?.first(where: { $0.name == "code" })?.value,
           let code = ShareCode.normalize(queryCode) {
            return code
        }
        let pathCode = url.path.split(separator: "/").last.map(String.init) ?? ""
        return ShareCode.normalize(pathCode)
    }

    private static func snapshot(in text: String) -> FridgeSnapshot? {
        guard let start = text.range(of: "icebox://") else {
            return nil
        }
        let tail = text[start.lowerBound...]
        let token = tail.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? String(tail)
        guard let url = URL(string: token) else {
            return nil
        }
        return snapshot(from: url)
    }
}

enum FridgeShareError: LocalizedError {
    case iCloudUnavailable
    case notFound
    case invalidCode

    var errorDescription: String? {
        switch self {
        case .iCloudUnavailable:
            return "Ice Box couldn't reach iCloud, so this code isn't published yet. Send the share link instead. Opening that link merges this fridge. Joining with only the 6-letter code works after iCloud is turned on for the app."
        case .notFound:
            return "No fridge is published for that code yet. Ask them to tap Sync to iCloud, or paste the share link they sent."
        case .invalidCode:
            return "Enter the 6-letter share code, or paste the share link."
        }
    }
}

enum FridgeCloud {
    private static let recordType = "FridgeShare"

    static func publish(_ snapshot: FridgeSnapshot) async throws {
        let container = CKContainer.default()
        let status = try await container.accountStatus()
        guard status == .available else {
            throw FridgeShareError.iCloudUnavailable
        }
        let database = container.publicCloudDatabase
        let recordID = CKRecord.ID(recordName: "Fridge-\(snapshot.code)")
        let record: CKRecord
        do {
            record = try await database.record(for: recordID)
        } catch let error as CKError where error.code == .unknownItem {
            record = CKRecord(recordType: recordType, recordID: recordID)
        }
        record["payload"] = snapshot.encodedPayload() as NSString
        record["code"] = snapshot.code as NSString
        record["fridgeName"] = snapshot.fridgeName as NSString
        _ = try await database.save(record)
    }

    static func fetch(code: String) async throws -> FridgeSnapshot {
        let container = CKContainer.default()
        let status = try await container.accountStatus()
        guard status == .available else {
            throw FridgeShareError.iCloudUnavailable
        }
        let recordID = CKRecord.ID(recordName: "Fridge-\(code)")
        do {
            let record = try await container.publicCloudDatabase.record(for: recordID)
            guard let payload = record["payload"] as? String,
                  let snapshot = FridgeSnapshot.decode(payload) else {
                throw FridgeShareError.notFound
            }
            return snapshot
        } catch let error as CKError where error.code == .unknownItem {
            throw FridgeShareError.notFound
        } catch let error as FridgeShareError {
            throw error
        } catch {
            throw FridgeShareError.iCloudUnavailable
        }
    }
}

@MainActor
enum FridgeMerger {
    /// Same name and unit stay as one item. Quantity becomes the larger amount so a join cannot double food that both people already counted.
    @discardableResult
    static func merge(
        _ snapshot: FridgeSnapshot,
        into context: ModelContext,
        items: [GroceryItem],
        household: Household?
    ) -> String {
        var known = Set(items.map { key(name: $0.name, unit: $0.unit) })
        var added = 0
        var kept = 0

        for shared in snapshot.items {
            let trimmed = shared.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let itemKey = key(name: trimmed, unit: shared.unit)
            guard !trimmed.isEmpty else {
                continue
            }
            if let existing = items.first(where: { key(name: $0.name, unit: $0.unit) == itemKey }) {
                kept += 1
                if shared.useSoon {
                    existing.useSoon = true
                }
                if existing.packageDate == nil {
                    existing.packageDate = shared.packageDate
                }
                if existing.purchaseDate == nil {
                    existing.purchaseDate = shared.purchaseDate
                }
                if shared.quantity > existing.quantity {
                    existing.quantity = shared.quantity
                }
                existing.updatedAt = .now
            } else if known.insert(itemKey).inserted {
                context.insert(
                    GroceryItem(
                        name: trimmed,
                        quantity: shared.quantity,
                        unit: shared.unit,
                        purchaseDate: shared.purchaseDate,
                        packageDate: shared.packageDate,
                        useSoon: shared.useSoon
                    )
                )
                added += 1
            }
        }

        if let household, household.shareCode != snapshot.code {
            household.shareCode = snapshot.code
            let name = snapshot.fridgeName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty {
                household.fridgeName = name
            }
        }

        if added == 0 {
            return kept == 0
                ? "\(snapshot.fridgeName) has no items to add."
                : "Those items are already in your fridge."
        }
        let noun = added == 1 ? "item" : "items"
        return "Added \(added) \(noun) from \(snapshot.fridgeName)."
    }

    private static func key(name: String, unit: String) -> String {
        "\(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())|\(unit.lowercased())"
    }
}
