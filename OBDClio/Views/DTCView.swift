import SwiftUI

struct DTCView: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var confirmClear = false
    @State private var confirmClearAgain = false
    @State private var isWorking = false

    private var report: DTCReport { manager.dtcReport }

    var body: some View {
        NavigationStack {
            List {
                statusSection

                if let error = report.error {
                    Section {
                        Label(error, systemImage: "exclamationmark.octagon")
                            .foregroundColor(.red)
                    }
                }

                if report.date != nil {
                    codesSection(title: "Codes mémorisés (confirmés)", codes: report.stored,
                                 emptyText: "Aucun code mémorisé.",
                                 missingText: "Le calculateur n'a pas répondu au mode 03.")
                    codesSection(title: "Codes en attente (détectés une fois)", codes: report.pending,
                                 emptyText: "Aucun code en attente.",
                                 missingText: "Mode 07 non supporté par ce calculateur.")
                    if report.permanentChecked {
                        codesSection(title: "Codes permanents", codes: report.permanent,
                                     emptyText: "Aucun code permanent.",
                                     missingText: "Mode 0A non supporté.")
                    }
                    if let frame = report.freezeFrame {
                        freezeFrameSection(frame)
                    }
                    if let monitor = report.monitor {
                        readinessSection(monitor)
                    }
                    clearSection
                }
            }
            .darkListBackground()
            .navigationTitle("Codes défauts")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable { await read() }
            .confirmationDialog("Effacer les codes défauts ?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Effacer les codes", role: .destructive) { confirmClearAgain = true }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("Moteur à l'arrêt, contact mis. L'effacement éteint le témoin, supprime l'arrêt sur image et remet à zéro les tests de préparation (il faudra rouler pour qu'ils soient de nouveau prêts, par exemple avant un contrôle technique). Cela ne répare pas la cause du défaut.")
            }
            .alert("Confirmer l'effacement", isPresented: $confirmClearAgain) {
                Button("Effacer", role: .destructive) {
                    Task {
                        isWorking = true
                        _ = await manager.clearDTCs()
                        isWorking = false
                    }
                }
                Button("Annuler", role: .cancel) {}
            } message: {
                Text("Pensez à noter les codes avant de les effacer.")
            }
        }
    }

    // MARK: - Sections

    private var statusSection: some View {
        Section {
            if let monitor = report.monitor {
                HStack(spacing: 14) {
                    Image(systemName: "engine.combustion.fill")
                        .font(.system(size: 30))
                        .foregroundColor(monitor.milOn ? .orange : .green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(monitor.milOn ? "Témoin moteur ALLUMÉ" : "Témoin moteur éteint")
                            .font(.headline)
                        Text("\(monitor.dtcCount) code(s) signalé(s) par le calculateur")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            Button {
                Task { await read() }
            } label: {
                HStack {
                    Label(report.date == nil ? "Lire les codes défauts" : "Relire les codes défauts", systemImage: "magnifyingglass")
                        .fontWeight(.semibold)
                    Spacer()
                    if isWorking || manager.operationInProgress != nil { ProgressView() }
                }
            }
            .disabled(!manager.state.isConnected || isWorking)
            if let date = report.date {
                Text("Dernière lecture : \(date.formatted(date: .omitted, time: .standard))")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        } footer: {
            if !manager.state.isConnected {
                Text("Connectez-vous d'abord à la voiture (contact mis).")
            }
        }
    }

    @ViewBuilder
    private func codesSection(title: String, codes: [DTCInfo]?, emptyText: String, missingText: String) -> some View {
        Section(title) {
            if let codes = codes {
                if codes.isEmpty {
                    Label(emptyText, systemImage: "checkmark.circle")
                        .foregroundColor(.green)
                } else {
                    ForEach(codes) { code in
                        NavigationLink {
                            DTCDetailView(info: code)
                        } label: {
                            DTCRow(info: code)
                        }
                    }
                }
            } else {
                Text(missingText)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func freezeFrameSection(_ frame: FreezeFrame) -> some View {
        Section {
            if let dtc = frame.dtc {
                InfoRow(label: "Code déclencheur", value: dtc)
            }
            ForEach(frame.items) { item in
                ForEach(PIDCatalog.signals(for: item.pid)) { signal in
                    if let value = signal.decode(item.data) {
                        InfoRow(label: signal.name, value: signal.format(value) + (signal.isEnumerated || signal.unit.isEmpty ? "" : " \(signal.unit)"))
                    }
                }
                if PIDCatalog.signals(for: item.pid).isEmpty {
                    InfoRow(label: PIDCatalog.pidName(item.pid), value: item.data.hexString)
                }
            }
        } header: {
            Text("Arrêt sur image (conditions au moment du défaut)")
        }
    }

    private func readinessSection(_ monitor: MonitorStatus) -> some View {
        Section {
            ForEach(monitor.monitors.filter { $0.available }) { item in
                HStack {
                    Image(systemName: item.complete ? "checkmark.circle.fill" : "hourglass.circle")
                        .foregroundColor(item.complete ? .green : .orange)
                    Text(item.name)
                    Spacer()
                    Text(item.complete ? "Prêt" : "Non prêt")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            let unavailable = monitor.monitors.filter { !$0.available }.map { $0.name }
            if !unavailable.isEmpty {
                Text("Non surveillés sur ce véhicule : " + unavailable.joined(separator: ", "))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        } header: {
            Text("Tests de préparation (readiness)")
        } footer: {
            Text(monitor.isDiesel ? "Moteur diesel (allumage par compression)." : "Moteur essence (allumage commandé).")
        }
    }

    private var clearSection: some View {
        Section {
            Button(role: .destructive) {
                confirmClear = true
            } label: {
                Label("Effacer les codes défauts", systemImage: "trash")
            }
            .disabled(!manager.state.isConnected || isWorking)
        }
    }

    private func read() async {
        guard manager.state.isConnected else { return }
        isWorking = true
        await manager.readDTCs()
        isWorking = false
    }
}

struct DTCRow: View {
    let info: DTCInfo

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(info.code)
                .font(.system(.headline, design: .monospaced))
                .foregroundColor(color)
                .frame(width: 70, alignment: .leading)
            VStack(alignment: .leading, spacing: 3) {
                Text(info.description)
                    .font(.subheadline)
                HStack(spacing: 6) {
                    Text(info.kind.rawValue)
                    if !info.ecu.isEmpty { Text("· calculateur 0x\(info.ecu)") }
                    if info.clioTip != nil {
                        Image(systemName: "lightbulb.fill").foregroundColor(Theme.accent)
                    }
                }
                .font(.caption2)
                .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var color: Color {
        switch info.kind {
        case .stored: return .orange
        case .pending: return .yellow
        case .permanent: return .red
        }
    }
}

struct DTCDetailView: View {
    let info: DTCInfo

    var body: some View {
        List {
            Section {
                Text(info.code)
                    .font(.system(size: 40, weight: .bold, design: .monospaced))
                Text(info.description)
                    .font(.title3)
            }
            Section("Détails") {
                InfoRow(label: "Système", value: info.system)
                InfoRow(label: "Sous-système", value: DTCDatabase.subsystemName(for: info.code))
                InfoRow(label: "Type", value: info.isManufacturerSpecific ? "Spécifique constructeur" : "Générique (norme SAE/ISO)")
                InfoRow(label: "État", value: info.kind.rawValue)
                if !info.ecu.isEmpty {
                    InfoRow(label: "Calculateur", value: "0x\(info.ecu)")
                }
            }
            if let tip = info.clioTip {
                Section("Piste fréquente sur Clio 2") {
                    Label(tip, systemImage: "lightbulb")
                }
            }
            Section {
                Text("La description indique le circuit ou la fonction en défaut, pas forcément la pièce à changer : contrôlez connecteurs, câblage et alimentation avant de remplacer un capteur.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .darkListBackground()
        .navigationTitle(info.code)
        .navigationBarTitleDisplayMode(.inline)
    }
}
