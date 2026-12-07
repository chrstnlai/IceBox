//
//  IceBoxApp.swift
//  IceBox
//
//  Created by Christine Lai on 12/6/26.
//

import SwiftData
import SwiftUI

@main
struct IceBoxApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [GroceryItem.self, Household.self])
    }
}
