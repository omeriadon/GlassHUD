//
//  ContentView.swift
//  GlassHUD
//
//  Created by Adon Omeri on 22/4/2026.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var settings: HUDSettings

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Enable HUD replacement", isOn: $settings.hudReplacementEnabled)
            Text("GlassHUDWorker must be running to replace the system HUD.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .frame(width: 360)
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .environmentObject(HUDSettings())
    }
}
