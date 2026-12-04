//
//  MenuToggleItem.swift
//  PairPods
//
//  Created by m6511 on 21.04.2025.
//

import MacControlCenterUI
import SwiftUI

struct MenuToggleItem<Label: View>: View, MacControlCenterMenuItem {
    @Binding var isOn: Bool
    let label: () -> Label

    init(isOn: Binding<Bool>, @ViewBuilder label: @escaping () -> Label) {
        _isOn = isOn
        self.label = label
    }

    var body: some View {
        HighlightingMenuItem(height: .standardTextOnly) {
            Button {
                isOn.toggle()
            } label: {
                HStack {
                    label()
                        .foregroundColor(.primary)
                    Spacer()
                    Toggle("", isOn: .constant(isOn))
                        .labelsHidden()
                        .toggleStyle(.checkbox)
                        .allowsHitTesting(false)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
        }
    }
}

#Preview {
    MenuToggleItem(
        isOn: .constant(false)
    ) {
        Text("Menu Toggle Item")
    }
    .frame(width: 300, height: 100)
}
