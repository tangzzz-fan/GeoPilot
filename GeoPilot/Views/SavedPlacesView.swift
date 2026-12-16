import SwiftUI

struct SavedPlacesView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss

    let onSelect: (SavedPlace) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Favourites") {
                    if engine.favorites.isEmpty {
                        Text("No favourites saved yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(engine.favorites) { place in
                            placeRow(place)
                        }
                        .onDelete { offsets in
                            engine.favorites.remove(atOffsets: offsets)
                        }
                    }
                }

                Section("Recent History") {
                    if engine.history.isEmpty {
                        Text("No recent simulated locations.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(engine.history) { place in
                            placeRow(place)
                        }
                        .onDelete { offsets in
                            engine.history.remove(atOffsets: offsets)
                        }
                    }
                }
            }
            .navigationTitle("Saved Places")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func placeRow(_ place: SavedPlace) -> some View {
        Button {
            onSelect(place)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(place.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                Text(place.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }
}
