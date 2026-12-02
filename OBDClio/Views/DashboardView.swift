import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    @State private var showConnection = false
    @State private var showEditor = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    ConnectionBanner(showConnection: $showConnection)
                    RecordCard()
                    HStack(spacing: 12) {
                        RoundGauge(title: "Régime moteur", value: manager.value("0C"), unit: "tr/min",
                                   maxValue: settings.redline + 1000, redFrom: settings.redline)
                        RoundGauge(title: "Vitesse", value: manager.value("0D"), unit: "km/h", maxValue: 200)
                    }
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(settings.dashboardSignals, id: \.self) { id in
                            if let signal = PIDCatalog.byID[id] {
                                ValueTile(signal: signal)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            settings.dashboardSignals.removeAll { $0 == id }
                                        } label: {
                                            Label("Retirer du tableau de bord", systemImage: "minus.circle")
                                        }
                                    }
                            }
                        }
                    }
                    if manager.state.isConnected {
                        missingNotice
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
            .background(Theme.background)
            .navigationTitle("OBD Clio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showEditor = true
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                    }
                }
            }
            .sheet(isPresented: $showConnection) {
                ConnectionView()
            }
            .sheet(isPresented: $showEditor) {
                DashboardEditor()
            }
        }
    }

    /// Indique les valeurs du tableau de bord que le calculateur ne fournit pas.
    @ViewBuilder
    private var missingNotice: some View {
        let missing = settings.dashboardSignals.compactMap { PIDCatalog.byID[$0] }.filter { signal in
            if let pid = signal.pid { return !manager.supportedPIDs.contains(pid) }
            return false
        }
        if !missing.isEmpty {
            Text("Non fournies par le calculateur : " + missing.map { $0.shortName }.joined(separator: ", "))
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Choix et ordre des tuiles du tableau de bord.
struct DashboardEditor: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(settings.dashboardSignals, id: \.self) { id in
                        Text(PIDCatalog.byID[id]?.name ?? id)
                    }
                    .onMove { source, destination in
                        settings.dashboardSignals.move(fromOffsets: source, toOffset: destination)
                    }
                    .onDelete { offsets in
                        settings.dashboardSignals.remove(atOffsets: offsets)
                    }
                } header: {
                    Text("Affichées (glisser pour réordonner)")
                }

                ForEach(SignalCategory.allCases) { category in
                    let signals = manager.availableSignals.filter { $0.category == category && !settings.dashboardSignals.contains($0.id) }
                    if !signals.isEmpty {
                        Section(category.rawValue) {
                            ForEach(signals) { signal in
                                Button {
                                    settings.dashboardSignals.append(signal.id)
                                } label: {
                                    HStack {
                                        Image(systemName: "plus.circle.fill").foregroundColor(.green)
                                        VStack(alignment: .leading) {
                                            Text(signal.name).foregroundColor(.primary)
                                            if !signal.unit.isEmpty {
                                                Text(signal.unit).font(.caption).foregroundColor(.secondary)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Section {
                    Button("Rétablir le tableau de bord par défaut") {
                        settings.dashboardSignals = AppSettings.defaultDashboard(for: settings.fuelKind)
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Tableau de bord")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
    }
}
