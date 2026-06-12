//
//  GlintBackground.swift
//  Glint
//
//  Flat solid-black background shared by every screen. The `tint`/`animated`
//  parameters are kept for call-site compatibility but no longer paint any
//  color — the app uses a pure black canvas everywhere.
//

import SwiftUI

struct GlintBackground: View {
    var tint: Color = GlintColor.glintCyan
    var animated: Bool = true

    var body: some View {
        GlintColor.background.ignoresSafeArea()
    }
}

#Preview {
    GlintBackground()
}
