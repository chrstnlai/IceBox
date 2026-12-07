//
//  FridgeInteriorView.swift
//  IceBox
//

import SwiftUI

struct FridgeInteriorView: View {
    let items: [GroceryItem]
    let onClose: () -> Void
    let onShare: () -> Void
    let onAdd: () -> Void
    let onSelect: (GroceryItem) -> Void
    let onLater: (String) -> Void

    private var attentionCount: Int {
        items.filter(\.needsAttention).count
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image("FridgeInterior")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
                    .clipped()

                ForEach(Array(placedItems.enumerated()), id: \.offset) { _, placed in
                    if let item = placed.item {
                        shelfItem(item)
                            .position(FridgePhoto.point(
                                xFraction: placed.x,
                                yFraction: placed.y,
                                in: geo.size
                            ))
                            .onTapGesture { onSelect(item) }
                    } else if let extra = placed.extraCount {
                        extraChip(extra)
                            .position(FridgePhoto.point(
                                xFraction: placed.x,
                                yFraction: placed.y,
                                in: geo.size
                            ))
                    }
                }

                VStack {
                    HStack(alignment: .center) {
                        Button(action: onClose) {
                            Text("Close")
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close fridge")

                        Button(action: onShare) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .padding(8)
                                .background(.ultraThinMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Share fridge")

                        Spacer()

                        if !items.isEmpty {
                            freshness
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, max(geo.safeAreaInsets.top, 54) + 4)

                    Spacer()

                    HStack(alignment: .top) {
                        laterButton("Scan Receipt", systemImage: "doc.text.viewfinder")
                        laterButton("Snap Food", systemImage: "camera")
                        addButton
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, max(geo.safeAreaInsets.bottom, 12) + 8)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }

    private var freshness: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(attentionCount == 0 ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
            Text(attentionCount == 0 ? "All fresh" : "\(attentionCount) use soon")
                .font(.subheadline.weight(.medium))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .accessibilityElement(children: .combine)
    }

    private func shelfItem(_ item: GroceryItem) -> some View {
        VStack(spacing: 2) {
            Text(FoodGlyph.emoji(for: item.name))
                .font(.system(size: 40))
                .overlay(alignment: .topTrailing) {
                    if item.needsAttention {
                        Circle()
                            .fill(Color.orange)
                            .frame(width: 9, height: 9)
                            .offset(x: 4, y: -2)
                    }
                }
            Text(item.name)
                .font(.caption.weight(.semibold))
                .foregroundStyle(item.needsAttention ? Color.orange : Color.black.opacity(0.82))
                .lineLimit(1)
                .frame(maxWidth: 88)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.name), \(item.quantityLabel). \(item.dateLabel)")
        .accessibilityHint("Edits this item")
    }

    private func extraChip(_ count: Int) -> some View {
        Text("+\(count)")
            .font(.headline)
            .foregroundStyle(.black.opacity(0.75))
            .frame(width: 64, height: 64)
            .background(.ultraThinMaterial, in: Circle())
            .onTapGesture { onLater("More") }
            .accessibilityLabel("\(count) more items saved")
    }

    private func laterButton(_ title: String, systemImage: String) -> some View {
        Button {
            onLater(title)
        } label: {
            actionLabel(title, systemImage: systemImage)
        }
        .buttonStyle(.plain)
    }

    private var addButton: some View {
        Button(action: onAdd) {
            actionLabel("Type It In", systemImage: "keyboard")
        }
        .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String, systemImage: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.title3)
            Text(title)
                .font(.caption2.weight(.medium))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.black.opacity(0.82))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var placedItems: [PlacedFood] {
        let columns: [CGFloat] = [0.28, 0.50, 0.72]
        // Wire shelves, then the open floor above the drawers.
        // Y is the shelf line. The food is shifted up so it sits on that line.
        let shelves: [CGFloat] = [0.278, 0.438, 0.590, 0.700]
        let capacity = columns.count * shelves.count
        let visible = Array(items.prefix(capacity))
        let extra = items.count - visible.count

        var placed: [PlacedFood] = visible.enumerated().map { index, item in
            let column = index % columns.count
            let row = index / columns.count
            return PlacedFood(
                item: item,
                extraCount: nil,
                x: columns[column],
                y: shelves[row]
            )
        }

        if extra > 0, let last = placed.indices.last {
            let slot = placed[last]
            placed[last] = PlacedFood(
                item: nil,
                extraCount: extra + 1,
                x: slot.x,
                y: slot.y
            )
        }
        return placed
    }
}

private struct PlacedFood {
    let item: GroceryItem?
    let extraCount: Int?
    let x: CGFloat
    let y: CGFloat
}

enum FridgePhoto {
    static let size = CGSize(width: 402, height: 874)

    static func displayedRect(in viewSize: CGSize) -> CGRect {
        let scale = max(viewSize.width / size.width, viewSize.height / size.height)
        let width = size.width * scale
        let height = size.height * scale
        return CGRect(
            x: (viewSize.width - width) / 2,
            y: viewSize.height - height,
            width: width,
            height: height
        )
    }

    static func point(xFraction: CGFloat, yFraction: CGFloat, in viewSize: CGSize) -> CGPoint {
        let rect = displayedRect(in: viewSize)
        return CGPoint(
            x: rect.minX + rect.width * xFraction,
            y: rect.minY + rect.height * yFraction
        )
    }
}

enum FoodGlyph {
    static func emoji(for name: String) -> String {
        let normalized = name.lowercased()
        let matches: [(String, String)] = [
            ("spinach", "🥬"), ("lettuce", "🥬"), ("kale", "🥬"), ("cabbage", "🥬"),
            ("mango", "🥭"), ("apple", "🍎"), ("banana", "🍌"), ("orange", "🍊"),
            ("watermelon", "🍉"), ("grape", "🍇"), ("strawberr", "🍓"), ("berr", "🫐"),
            ("lemon", "🍋"), ("lime", "🍋"), ("tomato", "🍅"), ("carrot", "🥕"),
            ("broccoli", "🥦"), ("pepper", "🫑"), ("avocado", "🥑"), ("potato", "🥔"),
            ("corn", "🌽"), ("egg", "🥚"), ("milk", "🥛"), ("yogurt", "🥛"),
            ("cheese", "🧀"), ("butter", "🧈"), ("chicken", "🍗"), ("beef", "🥩"),
            ("meat", "🥩"), ("bacon", "🥓"), ("fish", "🐟"), ("salmon", "🐟"),
            ("bread", "🍞"), ("rice", "🍚"), ("juice", "🧃"), ("tofu", "🧊"),
            ("leftover", "🥡"), ("soup", "🥣")
        ]
        for (key, emoji) in matches where normalized.contains(key) {
            return emoji
        }
        return "🥫"
    }
}
