import SwiftUI

/// Quick tips shown the first time a player taps a celestial body.
struct FlightNotesCard: View {
    @Bindable var model: AppModel

    private let tips: [(String, String)] = [
        ("hand.tap", "Double-tap a body to lock the camera onto it and open the 3-screen monitor."),
        ("arrow.up.and.down.and.arrow.left.and.right", "Drag empty space to pan; pinch or scroll to zoom from 0.00001× to 1000×."),
        ("sparkles", "Inventory arms a spawn brush: tap to place copies, drag backwards to slingshot."),
        ("forward.fill", "Time warp runs from −30,000 yrs/s through pause to +300,000 yrs/s."),
        ("flashlight.on.fill", "The space laser boils oceans and melts crust; bodies cool with time."),
        ("trash", "Erase a body from the bottom of monitor Screen 3: 🗑️ Trash → Proceed.")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("🛰️ Flight Notes").font(.headline)
                Spacer()
                Button { model.flightNotesVisible = false } label: { Image(systemName: "xmark.circle.fill").font(.title3) }
                    .buttonStyle(.plain).foregroundStyle(.secondary)
            }
            ForEach(tips, id: \.1) { icon, text in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: icon).frame(width: 22).foregroundStyle(Color.accentColor)
                    Text(text).font(.subheadline)
                }
            }
            Button("Got it") { model.flightNotesVisible = false }
                .buttonStyle(.borderedProminent).frame(maxWidth: .infinity)
        }
        .padding(18)
        .frame(maxWidth: 420)
        .hudPanel()
        .foregroundStyle(.white)
        .padding()
    }
}
