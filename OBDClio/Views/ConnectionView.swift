import SwiftUI

struct ConnectionView: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(manager.state.color)
                            .frame(width: 12, height: 12)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(manager.state.title).font(.headline)
                            if let detail = manager.state.detail {
                                Text(detail)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        Spacer()
                        if manager.state.isBusy { ProgressView() }
                    }
                    actionButtons
                }

                Section {
                    Picker("Type d'adaptateur", selection: $settings.connectionType) {
                        ForEach(ConnectionType.allCases) { type in
                            Label(type.rawValue, systemImage: type.icon).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(manager.state.isConnected || manager.state.isBusy)
                } header: {
                    Text("Liaison")
                } footer: {
                    Text(typeFooter)
                }

                switch settings.connectionType {
                case .bluetooth:
                    bluetoothSection
                case .wifi:
                    wifiSection
                case .demo:
                    Section {
                        Text("Le mode démo simule un ELM327 branché sur une Clio 2 1.2 16V (ligne K, KWP2000) avec un cycle de conduite et des codes défauts. Idéal pour découvrir l'application sans la voiture.")
                            .font(.callout)
                    }
                }

                if manager.state.isConnected {
                    Section("Adaptateur et calculateur") {
                        InfoRow(label: "Adaptateur", value: manager.info.elmVersion.isEmpty ? "—" : manager.info.elmVersion)
                        if !manager.info.deviceDescription.isEmpty {
                            InfoRow(label: "Description", value: manager.info.deviceDescription)
                        }
                        InfoRow(label: "Protocole", value: manager.info.protocolInfo.name)
                        InfoRow(label: "Calculateur(s)", value: manager.info.ecus.map { $0.isEmpty ? "—" : "0x\($0)" }.joined(separator: ", "))
                        InfoRow(label: "PID supportés", value: "\(manager.supportedPIDs.count)")
                        InfoRow(label: "Optimisation « 1 réponse »", value: manager.singleResponseActive ? "active" : "inactive")
                        InfoRow(label: "Débit de mesures", value: SignalDef.number(manager.requestsPerSecond, decimals: 1) + " /s")
                    }
                }
            }
            .navigationTitle("Connexion")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        switch manager.state {
        case .connected, .reconnecting:
            Button(role: .destructive) {
                manager.disconnect()
            } label: {
                Label("Déconnecter", systemImage: "xmark.circle")
            }
        case .connecting, .scanning:
            Button(role: .cancel) {
                manager.disconnect()
            } label: {
                Label("Annuler", systemImage: "xmark")
            }
        case .failed:
            Button {
                manager.retry()
            } label: {
                Label("Réessayer", systemImage: "arrow.clockwise")
            }
            Button(role: .destructive) {
                manager.disconnect()
            } label: {
                Label("Abandonner", systemImage: "xmark")
            }
        case .idle:
            Button {
                manager.connect()
            } label: {
                Label("Se connecter", systemImage: "bolt.horizontal.circle")
                    .fontWeight(.semibold)
            }
        }
    }

    private var typeFooter: String {
        switch settings.connectionType {
        case .bluetooth:
            return "Adaptateur ELM327 « Bluetooth 4.0 / BLE » obligatoire. Les modèles Bluetooth classiques (2.0, appairage avec code 1234) ne fonctionnent pas avec un iPhone : prenez un modèle WiFi ou BLE."
        case .wifi:
            return "Connectez d'abord l'iPhone au réseau WiFi de l'adaptateur dans Réglages > WiFi (ex. « WiFi_OBDII »), puis revenez ici."
        case .demo:
            return "Aucun adaptateur nécessaire."
        }
    }

    @ViewBuilder
    private var bluetoothSection: some View {
        Section {
            if !settings.lastBLEName.isEmpty {
                HStack {
                    Label(settings.lastBLEName, systemImage: "star.fill")
                    Spacer()
                    Button("Oublier") { manager.forgetDevice() }
                        .font(.caption)
                }
            }
            Button {
                manager.scanForDevices()
            } label: {
                Label(manager.state == .scanning ? "Recherche en cours…" : "Rechercher les adaptateurs", systemImage: "magnifyingglass")
            }
            ForEach(manager.devices) { device in
                Button {
                    manager.choose(device)
                } label: {
                    HStack {
                        Image(systemName: device.looksLikeOBD ? "car.fill" : "dot.radiowaves.left.and.right")
                            .foregroundColor(device.looksLikeOBD ? Theme.accent : .secondary)
                        VStack(alignment: .leading) {
                            Text(device.name).foregroundColor(.primary)
                            Text("Signal \(device.rssi) dBm").font(.caption2).foregroundColor(.secondary)
                        }
                        Spacer()
                        if device.looksLikeOBD {
                            Text("OBD").font(.caption2).padding(4)
                                .background(Capsule().fill(Theme.accent.opacity(0.25)))
                        }
                    }
                }
            }
        } header: {
            Text("Adaptateurs Bluetooth LE")
        } footer: {
            Text("Branchez l'adaptateur sur la prise OBD et mettez le contact. L'adaptateur choisi est mémorisé pour la reconnexion automatique.")
        }
    }

    private var wifiSection: some View {
        Section {
            HStack {
                Text("Adresse IP")
                Spacer()
                TextField("192.168.0.10", text: $settings.wifiHost)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numbersAndPunctuation)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            HStack {
                Text("Port")
                Spacer()
                TextField("35000", value: $settings.wifiPort, format: .number.grouping(.never))
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numberPad)
            }
            Button("Valeurs courantes : 192.168.0.10 : 35000") {
                settings.wifiHost = "192.168.0.10"
                settings.wifiPort = 35000
            }
            .font(.caption)
        } header: {
            Text("Adaptateur WiFi")
        } footer: {
            Text("Autres réglages possibles selon les modèles : 192.168.1.10:35000 ou 192.168.0.123:35000. À la première connexion, autorisez l'accès au réseau local.")
        }
    }
}
