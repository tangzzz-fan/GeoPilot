import SwiftUI

struct RouteLibraryView: View {
    @Environment(LocationEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss

    @State private var routeName = ""
    @State private var errorMessage: String?
    @State private var confirmationMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if engine.previewedRouteCoordinates.count >= 2 {
                        TextField("Route name", text: $routeName)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)

                        Text("\(engine.previewedRouteCoordinates.count) points · \(engine.unitSystem.formatDistance(meters: engine.routeTotalDistanceMeters)) · \(engine.routeMode.title)")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Button {
                            saveCurrentRoute()
                        } label: {
                            Label("Save Current Route", systemImage: "square.and.arrow.down")
                        }
                    } else {
                        Text("No route preview. Import a GPX route, draw one on the map, or choose an Apple Maps route first.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Current Preview")
                }

                if let confirmationMessage {
                    Section {
                        Label(confirmationMessage, systemImage: "checkmark.circle.fill")
                            .font(.footnote)
                            .foregroundStyle(.green)
                    }
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                if engine.isRouteActive || engine.isJoystickPresented {
                    Section {
                        Label("Stop the active route or close the joystick before loading another saved route.", systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Section {
                    if engine.savedRoutes.isEmpty {
                        Text("No saved routes yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(engine.savedRoutes) { route in
                            Button {
                                load(route)
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(route.name)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.primary)
                                        Text("\(route.mode.title) · \(route.pointCount) points · \(engine.unitSystem.formatDistance(meters: route.totalDistanceMeters))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        Text("Saved \(route.createdAt.formatted(date: .abbreviated, time: .shortened))")
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                        .flipsForRightToLeftLayoutDirection(true)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Loads this route for preview")
                            .disabled(engine.isRouteActive || engine.isJoystickPresented)
                        }
                        .onDelete(perform: deleteRoutes)
                    }
                } header: {
                    Text("Saved Routes")
                } footer: {
                    Text("Tap a route to preview it. Swipe left to delete. Stop the active route or close the joystick before loading another route.")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Saved Routes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                if routeName.isEmpty, engine.previewedRouteCoordinates.count >= 2 {
                    routeName = engine.previewedRouteName
                }
            }
        }
    }

    private func saveCurrentRoute() {
        do {
            let route = try engine.saveCurrentRouteToLibrary(name: routeName)
            routeName = route.name
            confirmationMessage = "Saved '\(route.name)' to your route library."
            errorMessage = nil
        } catch {
            confirmationMessage = nil
            errorMessage = error.localizedDescription
        }
    }

    private func load(_ route: SavedRoute) {
        do {
            try engine.loadSavedRoute(route)
            dismiss()
        } catch {
            confirmationMessage = nil
            errorMessage = error.localizedDescription
        }
    }

    private func deleteRoutes(at offsets: IndexSet) {
        let ids = offsets.map { engine.savedRoutes[$0].id }
        ids.forEach { engine.deleteSavedRoute(id: $0) }
    }
}
