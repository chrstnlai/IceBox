//
//  Household.swift
//  IceBox
//

import Foundation
import SwiftData

@Model
final class Household {
    var fridgeName: String
    var memberName: String
    var shareCode: String

    init(fridgeName: String, memberName: String, shareCode: String) {
        self.fridgeName = fridgeName
        self.memberName = memberName
        self.shareCode = shareCode
    }
}
