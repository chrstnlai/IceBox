//
//  ShareFridgeView.swift
//  IceBox
//

import SwiftData
import SwiftUI
import UIKit

struct ShareFridgeView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var households: [Household]
    @Query private var items: [GroceryItem]

    @State private var joinText = ""
    @State private var didCopy = false
    @State private var isWorking = false
    @State private var notice: String?

    var body: some View {
        NavigationStack {
            Form {
                if let household {
                    householdSection(household)
                    inviteSection(household)
                    joinSection
                } else {
                    ProgressView("Preparing your fridge code")
                }
            }
            .navigationTitle("Share Fridge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onAppear(perform: prepareHousehold)
        .alert("Ice Box", isPresented: noticeIsPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice ?? "")
        }
    }

    private var household: Household? {
        households.first
    }

    private func householdSection(_ household: Household) -> some View {
        Section {
            TextField("Fridge name", text: Bindable(household).fridgeName)
                .textInputAutocapitalization(.words)
            TextField("Your name", text: Bindable(household).memberName)
                .textInputAutocapitalization(.words)
            HStack {
                Text("Share Code")
                Spacer()
                Text(household.shareCode)
                    .font(.title3.monospaced().weight(.bold))
                    .textSelection(.enabled)
            }
        } header: {
            Text("Your Household")
        }
    }

    private func inviteSection(_ household: Household) -> some View {
        Section {
            ShareLink(item: snapshot(for: household).shareMessage) {
                Label("Share Fridge Link", systemImage: "square.and.arrow.up")
            }
            Button {
                UIPasteboard.general.string = household.shareCode
                didCopy = true
            } label: {
                Label(didCopy ? "Copied" : "Copy Share Code", systemImage: didCopy ? "checkmark" : "doc.on.doc")
            }
            Button {
                Task { await sync(household) }
            } label: {
                if isWorking {
                    HStack {
                        ProgressView()
                        Text("Syncing to iCloud")
                    }
                } else {
                    Label("Sync to iCloud", systemImage: "icloud.and.arrow.up")
                }
            }
            .disabled(isWorking)
        } header: {
            Text("Invite Roommates")
        } footer: {
            Text("Share your code or send a fridge snapshot. Roommates can join and sync items.")
        }
    }

    private var joinSection: some View {
        Section {
            TextField("Enter 6-letter code", text: $joinText)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button {
                Task { await join() }
            } label: {
                Label("Join & Merge Items", systemImage: "person.2.fill")
            }
            .disabled(joinText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isWorking)
        } header: {
            Text("Join a Fridge")
        } footer: {
            Text("A code joins a fridge that was synced to iCloud. A share link merges the snapshot inside the link.")
        }
    }

    private var noticeIsPresented: Binding<Bool> {
        Binding(
            get: { notice != nil },
            set: { isShown in
                if !isShown {
                    notice = nil
                }
            }
        )
    }

    private func prepareHousehold() {
        guard households.isEmpty else {
            return
        }
        modelContext.insert(
            Household(
                fridgeName: "My Fridge",
                memberName: "",
                shareCode: ShareCode.make()
            )
        )
    }

    private func snapshot(for household: Household) -> FridgeSnapshot {
        FridgeSnapshot(household: household, items: items)
    }

    @MainActor
    private func sync(_ household: Household) async {
        isWorking = true
        defer { isWorking = false }
        let snapshot = snapshot(for: household)
        do {
            try await FridgeCloud.publish(snapshot)
            let count = snapshot.items.count
            let noun = count == 1 ? "item" : "items"
            notice = "Synced \(count) \(noun) for code \(snapshot.code)."
        } catch let error as FridgeShareError {
            notice = error.localizedDescription
        } catch {
            notice = FridgeShareError.iCloudUnavailable.localizedDescription
        }
    }

    @MainActor
    private func join() async {
        let parsed = FridgeJoin.parse(joinText)
        guard parsed.code != nil || parsed.snapshot != nil else {
            notice = FridgeShareError.invalidCode.localizedDescription
            return
        }
        isWorking = true
        defer { isWorking = false }

        let snapshot: FridgeSnapshot
        if let embedded = parsed.snapshot {
            snapshot = embedded
        } else if let code = parsed.code {
            do {
                snapshot = try await FridgeCloud.fetch(code: code)
            } catch let error as FridgeShareError {
                notice = error.localizedDescription
                return
            } catch {
                notice = FridgeShareError.iCloudUnavailable.localizedDescription
                return
            }
        } else {
            notice = FridgeShareError.invalidCode.localizedDescription
            return
        }

        notice = FridgeMerger.merge(
            snapshot,
            into: modelContext,
            items: items,
            household: household
        )
        joinText = ""
    }
}
