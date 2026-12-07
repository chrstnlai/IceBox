//
//  GroceryFormView.swift
//  IceBox
//

import SwiftData
import SwiftUI

struct GroceryDraft {
    var name: String
    var quantity: Double
    var unit: String
    var recordsPurchaseDate: Bool
    var purchaseDate: Date
    var recordsPackageDate: Bool
    var packageDate: Date
    var useSoon: Bool

    init(item: GroceryItem?) {
        name = item?.name ?? ""
        quantity = item?.quantity ?? 1
        unit = item?.unit ?? GroceryItem.units[0]
        recordsPurchaseDate = item?.purchaseDate != nil
        purchaseDate = item?.purchaseDate ?? .now
        recordsPackageDate = item?.packageDate != nil
        packageDate = item?.packageDate ?? .now
        useSoon = item?.useSoon ?? false
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var canSave: Bool {
        !trimmedName.isEmpty && quantity > 0
    }
}

struct GroceryFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let item: GroceryItem?

    @State private var draft: GroceryDraft
    @State private var showValidation = false

    init(item: GroceryItem?) {
        self.item = item
        _draft = State(initialValue: GroceryDraft(item: item))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What's going in the fridge?", text: $draft.name)
                        .textInputAutocapitalization(.words)
                    Stepper(value: $draft.quantity, in: 0.5...99, step: 0.5) {
                        Text("Quantity  \(quantityText)")
                    }
                    Picker("Unit", selection: $draft.unit) {
                        ForEach(GroceryItem.units, id: \.self) { unit in
                            Text(unit).tag(unit)
                        }
                    }
                } header: {
                    Text("Item")
                } footer: {
                    Text("Quantity is what you still have, not what you bought.")
                }

                Section {
                    Toggle("I know the purchase date", isOn: $draft.recordsPurchaseDate)
                    if draft.recordsPurchaseDate {
                        DatePicker(
                            "Purchased",
                            selection: $draft.purchaseDate,
                            displayedComponents: .date
                        )
                    }
                    Toggle("I know the package date", isOn: $draft.recordsPackageDate)
                    if draft.recordsPackageDate {
                        DatePicker(
                            "Use by",
                            selection: $draft.packageDate,
                            displayedComponents: .date
                        )
                    }
                } header: {
                    Text("Dates")
                } footer: {
                    Text("Leave a date off if you do not know it. Ice Box keeps that date unknown and will not invent one.")
                }

                Section {
                    Toggle("Use this soon", isOn: $draft.useSoon)
                } footer: {
                    Text("Turn this on when you want the item called out even if the date is missing or still far away.")
                }

                if showValidation && !draft.canSave {
                    Section {
                        Text("Add a name and a quantity greater than zero.")
                            .foregroundStyle(.red)
                    }
                }

                if item != nil {
                    Section {
                        Button("Remove from fridge", role: .destructive) {
                            remove()
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? "Stock Your Fridge" : "Edit item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!draft.canSave)
                }
            }
        }
    }

    private var quantityText: String {
        draft.quantity.rounded() == draft.quantity
            ? String(Int(draft.quantity))
            : draft.quantity.formatted(.number.precision(.fractionLength(1)))
    }

    private func save() {
        guard draft.canSave else {
            showValidation = true
            return
        }

        let purchase = draft.recordsPurchaseDate ? draft.purchaseDate : nil
        let package = draft.recordsPackageDate ? draft.packageDate : nil

        if let item {
            item.name = draft.trimmedName
            item.quantity = draft.quantity
            item.unit = draft.unit
            item.purchaseDate = purchase
            item.packageDate = package
            item.useSoon = draft.useSoon
            item.updatedAt = .now
        } else {
            let newItem = GroceryItem(
                name: draft.trimmedName,
                quantity: draft.quantity,
                unit: draft.unit,
                purchaseDate: purchase,
                packageDate: package,
                useSoon: draft.useSoon
            )
            modelContext.insert(newItem)
        }
        dismiss()
    }

    private func remove() {
        if let item {
            modelContext.delete(item)
        }
        dismiss()
    }
}
