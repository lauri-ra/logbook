//
//  BatchEntrySheet.swift
//  logbook
//
//  Retroactive batch entry: "N attempts on this route, sends at these
//  positions". Expands into N ordered attempts via DataStore.logBatch.
//  Positions shown 1-based; stored 0-based.
//

import SwiftUI

struct BatchEntrySheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppDataStore.self) private var dataStore

    let session: ClimbSession

    @State private var selectedRoute: Route?
    @State private var count = 5
    @State private var sentPositions: Set<Int> = []
    @State private var style: AttemptStyle = .lead
    @State private var showingRoutePicker = false
    @State private var errorMessage: String?

    private let columns = [GridItem(.adaptive(minimum: 44), spacing: 8)]
    private var isSport: Bool { selectedRoute?.discipline == .sport }

    var body: some View {
        NavigationStack {
            Form {
                Section("Route") {
                    Button { showingRoutePicker = true } label: {
                        HStack {
                            Text("Route").foregroundStyle(.primary)
                            Spacer()
                            Text(selectedRoute?.name ?? "Choose")
                                .foregroundStyle(selectedRoute == nil ? .secondary : .primary)
                        }
                    }
                }

                Section("Attempts") {
                    Stepper("Total: \(count)", value: $count, in: 1...30)
                        .onChange(of: count) { _, newValue in
                            sentPositions = sentPositions.filter { $0 < newValue }
                        }
                    if isSport {
                        Picker("Style", selection: $style) {
                            ForEach(AttemptStyle.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section {
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(0..<count, id: \.self) { position in
                            positionChip(position)
                        }
                    }
                    .padding(.vertical, 4)
                } header: {
                    Text("Tap the attempts that were sends")
                } footer: {
                    Text("\(sentPositions.count) of \(count) sent")
                }

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red)
                }
            }
            .navigationTitle("Batch Entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.disabled(selectedRoute == nil)
                }
            }
            .sheet(isPresented: $showingRoutePicker) {
                RoutePickerView(selection: $selectedRoute)
            }
        }
    }

    private func positionChip(_ position: Int) -> some View {
        let isSent = sentPositions.contains(position)
        return Button {
            if isSent { sentPositions.remove(position) } else { sentPositions.insert(position) }
        } label: {
            Text("\(position + 1)")
                .font(.subheadline.weight(.medium))
                .frame(width: 40, height: 40)
                .background(isSent ? Color.green : Color(.systemGray5), in: Circle())
                .foregroundStyle(isSent ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func save() {
        guard let route = selectedRoute else { return }
        do {
            try dataStore.logBatch(
                route: route,
                session: session,
                count: count,
                sentPositions: sentPositions,
                style: isSport ? style : nil
            )
            dismiss()
        } catch {
            errorMessage = "Could not save batch: \(error)"
        }
    }
}
