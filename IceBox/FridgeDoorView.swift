//
//  FridgeDoorView.swift
//  IceBox
//

import SwiftUI

struct FridgeDoorView: View {
    let itemCount: Int
    let onOpen: () -> Void
    let onShare: () -> Void

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image("FridgeDoor")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onOpen)

                VStack {
                    HStack {
                        Spacer()
                        Button(action: onShare) {
                            Label("Share", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(.black.opacity(0.55), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Share fridge")
                    }
                    .padding(.top, 64)
                    .padding(.horizontal, 20)

                    Spacer()
                    Button(action: onOpen) {
                        VStack(spacing: 3) {
                            Image(systemName: "hand.tap.fill")
                                .font(.title3)
                            Text("Tap to Open")
                                .font(.caption.weight(.semibold))
                            Text(countText)
                                .font(.caption2)
                                .opacity(0.85)
                        }
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .frame(width: 124, height: 124)
                        .background(.black.opacity(0.55), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 54)
                    .accessibilityLabel("Tap to open. \(countText)")
                }
            }
        }
        .ignoresSafeArea()
    }

    private var countText: String {
        switch itemCount {
        case 0:
            return "Nothing inside yet"
        case 1:
            return "1 item inside"
        default:
            return "\(itemCount) items inside"
        }
    }
}
