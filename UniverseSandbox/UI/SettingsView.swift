import SwiftUI
import UniverseCore

struct SettingsView: View {
    @Bindable var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset: Bool? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("Universe") {
                    Button("Reset to Solar System") { confirmReset = true }
                    Button("Reset to Empty Deep Space", role: .destructive) { confirmReset = false }
                    Button("Save snapshot now") {
                        model.save()
                        model.show(Banner(icon: "💾", text: "Universe saved"))
                    }
                }
                Section("Units") {
                    Picker("Default units", selection: $model.units) {
                        ForEach(UnitSystem.allCases) { u in Text("\(u.title) (\(u.shortTitle))").tag(u) }
                    }
                    Picker("Time-warp display", selection: $model.warpUnit) {
                        ForEach(TimeWarp.DisplayUnit.allCases) { Text($0.title).tag($0) }
                    }
                }
                Section("Audio") {
                    Toggle("🎷 Space Jazz music", isOn: $model.musicOn)
                    Toggle("Sound effects", isOn: $model.sfxOn)
                }
                Section("Display") {
                    Toggle("📏 1:1 True Scale", isOn: $model.trueScale)
                    Toggle("🌱 Habitable Zones", isOn: $model.showHabitableZones)
                    Toggle("Orbit trails", isOn: $model.showTrails)
                    Toggle("Name labels", isOn: $model.showLabels)
                }
                Section {
                    HStack {
                        Text("Room code")
                        Spacer()
                        Text("UNIV-42").font(.body.monospaced()).foregroundStyle(.secondary)
                    }
                    Label("Real-time multiplayer sync is coming in a future update.", systemImage: "person.2.wave.2")
                        .font(.footnote).foregroundStyle(.secondary)
                } header: {
                    Text("Multiplayer")
                }
                Section("Help") {
                    Button("Replay the 40-step tutorial") {
                        dismiss()
                        model.showTutorial = true
                    }
                    Button("Show flight notes") {
                        dismiss()
                        model.flightNotesVisible = true
                    }
                }
                Section {
                    LabeledContent("Version", value: "1.55 (iOS)")
                    LabeledContent("Catalog", value: "\(Catalog.totalCount.formatted()) objects")
                    LabeledContent("Physics", value: "Leapfrog N-body + Kepler")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Reset the universe?", isPresented: Binding(get: { confirmReset != nil }, set: { if !$0 { confirmReset = nil } }), titleVisibility: .visible) {
                Button(confirmReset == true ? "Reset to Solar System" : "Reset to Empty Deep Space", role: .destructive) {
                    model.resetUniverse(solarSystem: confirmReset == true)
                    confirmReset = nil
                    dismiss()
                }
            } message: {
                Text("All bodies and edits will be replaced.")
            }
        }
    }
}
