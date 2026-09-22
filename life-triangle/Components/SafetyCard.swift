//
//  SafetyCard.swift
//  life-triangle
//
//  Shared rounded card container used throughout the app (spec §39: large
//  rounded cards, frosted glass, native iOS spacing).
//

import SwiftUI

struct SafetyCard<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let title {
                Text(title)
                    .font(.headline)
            }
            content
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
