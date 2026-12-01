import SwiftUI

struct PlacePicker: View {
    @Binding var area: DemoArea
    let selected: Set<String>
    let running: Bool
    let choose: (CampusPlace) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                Section("View map area") {
                    Picker("Area", selection: $area) {
                        ForEach(DemoArea.allCases) { item in Text(item.rawValue).tag(item) }
                    }
                    Text("Changing the view keeps your real start and selected stops.").font(.caption)
                }
                Section("Choose a stop") {
                    ForEach(Campus.places.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { place in
                        Button {
                            choose(place)
                            dismiss()
                        } label: {
                            HStack {
                                Text(place.name)
                                Spacer()
                                Image(systemName: selected.contains(place.id) ? "checkmark.circle.fill" : "plus.circle")
                            }
                        }.disabled(running && selected.contains(place.id))
                            .accessibilityLabel((selected.contains(place.id) ? "Remove " : "Add ") + place.name)
                    }
                }
            }.searchable(text: $search, prompt: "Find a demo place")
                .navigationTitle("Places")
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}
