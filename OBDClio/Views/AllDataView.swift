import SwiftUI

/// Toutes les valeurs que le calculateur sait fournir, en direct.
struct AllDataView: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    @State private var search = ""

    var body: some View {
        NavigationStack {
            List {
                if !manager.state.isConnected {
                    Section {
                        EmptyStateView(icon: "antenna.radiowaves.left.and.right.slash",
                                       title: "Non connecté",
                                       message: "Connectez-vous depuis le tableau de bord pour voir toutes les valeurs disponibles sur votre Clio.")
                    }
                } else {
                    Section {
                        HStack {
                            Text("\(manager.supportedPIDs.count) PID supportés")
                            Spacer()
                            Text(SignalDef.number(manager.requestsPerSecond, decimals: 1) + " mesures/s")
                                .foregroundColor(.secondary)
                        }
                        .font(.caption)
                    } footer: {
                        Text("Ligne K (Clio 2) : environ 8 à 10 mesures par seconde au total. Appui long sur une valeur pour régler sa fréquence de lecture.")
                    }
                }

                ForEach(SignalCategory.allCases) { category in
                    let signals = filtered(in: category)
                    if !signals.isEmpty {
                        Section(category.rawValue) {
                            ForEach(signals) { signal in
                                SignalRow(signal: signal)
                            }
                        }
                    }
                }

                let unknown = unknownPIDs
                if !unknown.isEmpty {
                    Section {
                        ForEach(unknown, id: \.self) { pid in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(PIDCatalog.pidName(pid))
                                Text(manager.rawData[pid].map { "Octets : " + $0.hexString } ?? "—")
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(.secondary)
                            }
                        }
                    } header: {
                        Text("Autres PID (valeurs brutes)")
                    }
                }
            }
            .searchable(text: $search, prompt: "Rechercher une valeur")
            .darkListBackground()
            .navigationTitle("Toutes les données")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { manager.allDataVisible = true }
            .onDisappear { manager.allDataVisible = false }
        }
    }

    private func filtered(in category: SignalCategory) -> [SignalDef] {
        let base = manager.state.isConnected ? manager.availableSignals : []
        return base.filter { signal in
            guard signal.category == category else { return false }
            if search.isEmpty { return true }
            return signal.name.localizedCaseInsensitiveContains(search) || signal.shortName.localizedCaseInsensitiveContains(search)
        }
    }

    /// PID supportés sans décodage connu (affichés en hexadécimal).
    private var unknownPIDs: [UInt8] {
        guard manager.state.isConnected else { return [] }
        return manager.supportedPIDs
            .filter { !PIDCatalog.isSupportMask($0) && PIDCatalog.signals(for: $0).isEmpty }
            .filter { search.isEmpty || PIDCatalog.pidName($0).localizedCaseInsensitiveContains(search) }
            .sorted()
    }
}

struct SignalRow: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    let signal: SignalDef

    var body: some View {
        let value = manager.value(signal.id)
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(signal.name)
                    .font(.subheadline)
                HStack(spacing: 6) {
                    if let pid = signal.pid {
                        Text(String(format: "PID %02X", pid))
                        Text(periodLabel(settings.period(for: pid)))
                    } else {
                        Text("calculé")
                    }
                }
                .font(.caption2)
                .foregroundColor(.secondary)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 0) {
                Text(value.map { signal.format($0) } ?? "…")
                    .font(.system(signal.isEnumerated ? .footnote : .body, design: .rounded))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .foregroundColor(manager.isFresh(signal.id) ? .primary : .secondary)
                if !signal.isEnumerated && !signal.unit.isEmpty {
                    Text(signal.unit)
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
        }
        .contextMenu {
            if let pid = signal.pid {
                Section("Fréquence de lecture") {
                    Button("Rapide") { settings.setPeriod(1, for: pid) }
                    Button("Normale") { settings.setPeriod(3, for: pid) }
                    Button("Lente") { settings.setPeriod(10, for: pid) }
                    Button("Une seule fois") { settings.setPeriod(0, for: pid) }
                    Button("Ne pas lire", role: .destructive) { settings.setPeriod(-1, for: pid) }
                    Button("Par défaut") { settings.setPeriod(nil, for: pid) }
                }
            }
            if !settings.dashboardSignals.contains(signal.id) {
                Button {
                    settings.dashboardSignals.append(signal.id)
                } label: {
                    Label("Ajouter au tableau de bord", systemImage: "plus.square.on.square")
                }
            }
        }
    }

    private func periodLabel(_ period: Int) -> String {
        switch period {
        case ..<0: return "· non lu"
        case 0: return "· lu une fois"
        case 1: return "· rapide"
        case 2...4: return "· normal"
        default: return "· lent"
        }
    }
}
