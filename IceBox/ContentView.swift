//
//  ContentView.swift
//  IceBox
//

import SwiftData
import SwiftUI

struct ContentView: View {
    @Query private var items: [GroceryItem]

    @Environment(\.modelContext) private var modelContext
    @Query private var households: [Household]

    @State private var isOpen = false
    @State private var isAdding = false
    @State private var isSharing = false
    @State private var itemToEdit: GroceryItem?
    @State private var laterMessage: String?
    @State private var joinNotice: String?

    private var sortedItems: [GroceryItem] {
        FridgeSections.sort(items)
    }

    var body: some View {
        ZStack {
            if isOpen {
                FridgeInteriorView(
                    items: sortedItems,
                    onClose: { isOpen = false },
                    onShare: { isSharing = true },
                    onAdd: { isAdding = true },
                    onSelect: { itemToEdit = $0 },
                    onLater: { feature in
                        laterMessage = feature
                    }
                )
                .transition(.opacity)
            } else {
                FridgeDoorView(itemCount: items.count, onOpen: {
                    isOpen = true
                }, onShare: {
                    isSharing = true
                })
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.28), value: isOpen)
        .sheet(isPresented: $isAdding) {
            GroceryFormView(item: nil)
        }
        .sheet(isPresented: $isSharing) {
            ShareFridgeView()
        }
        .onOpenURL { url in
            joinNotice = opened(url)
            if joinNotice != nil {
                isOpen = true
            }
        }
        .alert("Ice Box", isPresented: joinNoticeIsPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(joinNotice ?? "")
        }
        .sheet(item: $itemToEdit) { item in
            GroceryFormView(item: item)
        }
        .alert(laterTitle, isPresented: laterIsPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(laterDetail)
        }
    }

    private var laterTitle: String {
        switch laterMessage {
        case "Scan Receipt":
            return "Scan Receipt"
        case "Snap Food":
            return "Snap Food"
        case "More":
            return "Still in the fridge"
        default:
            return "Not in this version"
        }
    }

    private var laterDetail: String {
        switch laterMessage {
        case "Scan Receipt":
            return "Receipt scanning is not in this version. Use Type It In so the fridge record stays something you actually entered."
        case "Snap Food":
            return "Food photos are not in this version. Use Type It In so the fridge record stays something you actually entered."
        case "More":
            return "Those items are saved. The shelves show the first ones, with use-soon food higher up. Remove or edit one if you want another to appear."
        default:
            return "Use Type It In to add what is actually in the fridge."
        }
    }

    private var joinNoticeIsPresented: Binding<Bool> {
        Binding(
            get: { joinNotice != nil },
            set: { isShown in
                if !isShown {
                    joinNotice = nil
                }
            }
        )
    }

    @MainActor
    private func opened(_ url: URL) -> String? {
        guard let snapshot = FridgeJoin.snapshot(from: url) else {
            return nil
        }
        return FridgeMerger.merge(
            snapshot,
            into: modelContext,
            items: items,
            household: ensureHousehold()
        )
    }

    private func ensureHousehold() -> Household {
        if let existing = households.first {
            return existing
        }
        var descriptor = FetchDescriptor<Household>()
        descriptor.fetchLimit = 1
        if let stored = try? modelContext.fetch(descriptor).first {
            return stored
        }
        let created = Household(
            fridgeName: "My Fridge",
            memberName: "",
            shareCode: ShareCode.make()
        )
        modelContext.insert(created)
        return created
    }

    private var laterIsPresented: Binding<Bool> {
        Binding(
            get: { laterMessage != nil },
            set: { isShown in
                if !isShown {
                    laterMessage = nil
                }
            }
        )
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [GroceryItem.self, Household.self], inMemory: true)
}
