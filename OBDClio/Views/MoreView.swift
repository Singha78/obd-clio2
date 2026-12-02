import SwiftUI

struct MoreView: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var showConnection = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        showConnection = true
                    } label: {
                        HStack {
                            Label("Connexion", systemImage: "bolt.horizontal.circle")
                            Spacer()
                            Text(manager.state.title)
                                .foregroundColor(manager.state.color)
                        }
                    }
                    NavigationLink {
                        VehicleInfoView()
                    } label: {
                        Label("Identification du véhicule", systemImage: "car.fill")
                    }
                }
                Section("Diagnostic avancé") {
                    NavigationLink {
                        Mode06View()
                    } label: {
                        Label("Tests embarqués (mode 06)", systemImage: "checklist")
                    }
                    NavigationLink {
                        TerminalView()
                    } label: {
                        Label("Terminal ELM327", systemImage: "terminal")
                    }
                    NavigationLink {
                        LogView()
                    } label: {
                        Label("Journal de communication", systemImage: "doc.text.magnifyingglass")
                    }
                }
                Section {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Réglages", systemImage: "gearshape")
                    }
                    NavigationLink {
                        HelpView()
                    } label: {
                        Label("Aide & compatibilité", systemImage: "questionmark.circle")
                    }
                }
                Section {
                    Text("OBD Clio " + appVersion)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .darkListBackground()
            .navigationTitle("Plus")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showConnection) { ConnectionView() }
        }
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version ?? ""
    }
}

// MARK: - Identification

struct VehicleInfoView: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var loading = false

    var body: some View {
        List {
            Section("Adaptateur") {
                InfoRow(label: "Version", value: manager.info.elmVersion.isEmpty ? "—" : manager.info.elmVersion)
                InfoRow(label: "Protocole", value: manager.info.protocolInfo.name)
                if !manager.info.protocolDescription.isEmpty {
                    InfoRow(label: "Protocole (ELM)", value: manager.info.protocolDescription)
                }
                InfoRow(label: "Calculateurs", value: manager.info.ecus.isEmpty ? "—" : manager.info.ecus.map { $0.isEmpty ? "?" : "0x\($0)" }.joined(separator: ", "))
                if let voltage = manager.value(Computed.battery) {
                    InfoRow(label: "Tension batterie", value: SignalDef.number(voltage, decimals: 1) + " V")
                }
            }
            Section("Calculateur moteur") {
                if let standard = manager.value("1C") {
                    InfoRow(label: "Norme OBD", value: PIDCatalog.obdStandardText(standard))
                }
                if let fuel = manager.value("51") {
                    InfoRow(label: "Carburant", value: PIDCatalog.fuelTypeText(fuel))
                }
                if let sensors = manager.value("13") {
                    InfoRow(label: "Sondes O2", value: PIDCatalog.o2PresentText(sensors, fourBanks: false))
                }
                InfoRow(label: "PID supportés", value: supportedList)
            }
            Section {
                Button {
                    Task {
                        loading = true
                        await manager.readVehicleInfo()
                        loading = false
                    }
                } label: {
                    HStack {
                        Label("Lire VIN / calibration (mode 09)", systemImage: "barcode.viewfinder")
                        Spacer()
                        if loading { ProgressView() }
                    }
                }
                .disabled(!manager.state.isConnected || loading)
                if let vehicle = manager.vehicleInfo {
                    if vehicle.supportedMode09.isEmpty {
                        Text("Le calculateur ne gère pas le mode 09 (normal sur la plupart des Clio 2 : le VIN figure sur la carte grise et la plaque constructeur).")
                            .font(.callout)
                            .foregroundColor(.secondary)
                    } else {
                        InfoRow(label: "VIN", value: vehicle.vin ?? "—")
                        ForEach(vehicle.calibrationIDs, id: \.self) { InfoRow(label: "Calibration", value: $0) }
                        ForEach(vehicle.cvns, id: \.self) { InfoRow(label: "CVN", value: $0) }
                        ForEach(vehicle.ecuNames, id: \.self) { InfoRow(label: "Nom calculateur", value: $0) }
                    }
                }
            } header: {
                Text("Identification")
            }
        }
        .darkListBackground()
        .navigationTitle("Identification")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var supportedList: String {
        let list = manager.supportedPIDs.filter { !PIDCatalog.isSupportMask($0) }.sorted()
        if list.isEmpty { return "—" }
        return list.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}

// MARK: - Mode 06

struct Mode06View: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var loading = false

    var body: some View {
        List {
            Section {
                Button {
                    Task {
                        loading = true
                        await manager.readMode06()
                        loading = false
                    }
                } label: {
                    HStack {
                        Label("Lire les résultats des tests", systemImage: "play.circle")
                        Spacer()
                        if loading { ProgressView() }
                    }
                }
                .disabled(!manager.state.isConnected || loading)
            } footer: {
                Text("Résultats des autotests du calculateur (catalyseur, sondes…), valeurs brutes non converties : l'échelle dépend du constructeur. « Réussi » signifie que la valeur respecte la limite du calculateur.")
            }

            if let results = manager.mode06Results {
                if results.isEmpty {
                    Section {
                        Text("Aucun résultat : le calculateur ne gère pas le mode 06.")
                            .foregroundColor(.secondary)
                    }
                } else {
                    Section("Résultats") {
                        ForEach(results) { result in
                            HStack {
                                Image(systemName: result.passed ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                    .foregroundColor(result.passed ? .green : .red)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(String(format: "Test %02X · composant %02X", result.testID, result.componentOrUnit))
                                        .font(.subheadline)
                                    Text(limitsText(result))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Text("\(result.value)")
                                    .font(.system(.body, design: .monospaced))
                            }
                        }
                    }
                }
            }
        }
        .darkListBackground()
        .navigationTitle("Tests embarqués")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func limitsText(_ result: Mode06Result) -> String {
        var parts: [String] = []
        if let minimum = result.minLimit { parts.append("min \(minimum)") }
        if let maximum = result.maxLimit { parts.append("max \(maximum)") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Terminal

struct TerminalEntry: Identifiable {
    let id = UUID()
    let command: String
    let response: String
}

struct TerminalView: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var command = ""
    @State private var entries: [TerminalEntry] = []
    @State private var sending = false
    @FocusState private var focused: Bool

    private let presets = ["ATI", "ATRV", "ATDP", "ATDPN", "0100", "0101", "0105", "010C", "03", "07", "0902", "AT@1"]

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        Text("Le relevé automatique est suspendu pendant l'utilisation du terminal. Les réglages de l'adaptateur sont rétablis en quittant cet écran.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        ForEach(entries) { entry in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("> " + entry.command)
                                    .foregroundColor(Theme.accent)
                                Text(entry.response)
                                    .foregroundColor(.primary)
                                    .textSelection(.enabled)
                            }
                            .font(.system(.footnote, design: .monospaced))
                            .id(entry.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: entries.count) { _ in
                    if let last = entries.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(presets, id: \.self) { preset in
                        Button(preset) { send(preset) }
                            .font(.system(.caption, design: .monospaced))
                            .buttonStyle(.bordered)
                    }
                }
                .padding(.horizontal)
            }
            .padding(.vertical, 6)
            HStack {
                TextField("Commande (ex. 010C)", text: $command)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.body, design: .monospaced))
                    .focused($focused)
                    .onSubmit { send(command) }
                    .textFieldStyle(.roundedBorder)
                Button {
                    send(command)
                } label: {
                    if sending { ProgressView() } else { Image(systemName: "paperplane.fill") }
                }
                .disabled(command.trimmingCharacters(in: .whitespaces).isEmpty || sending)
            }
            .padding()
        }
        .background(Theme.background)
        .navigationTitle("Terminal ELM327")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Effacer") { entries = [] }
            }
        }
        .onAppear { manager.terminalActive = true }
        .onDisappear { manager.terminalActive = false }
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, !sending else { return }
        sending = true
        command = ""
        Task {
            let response = await manager.sendTerminal(trimmed)
            entries.append(TerminalEntry(command: trimmed, response: response))
            sending = false
        }
    }
}

// MARK: - Journal

struct LogView: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var exportURL: URL?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(manager.logLines.enumerated()), id: \.offset) { item in
                        Text(item.element)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(item.element.contains("→") ? Theme.accent : .primary)
                            .id(item.offset)
                    }
                }
                .padding(10)
            }
            .onAppear {
                if !manager.logLines.isEmpty { proxy.scrollTo(manager.logLines.count - 1, anchor: .bottom) }
            }
        }
        .background(Theme.background)
        .navigationTitle("Journal")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                if let url = exportURL {
                    ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
                }
                Button("Vider") { manager.clearLog() }
            }
        }
        .onAppear { exportURL = manager.exportLog() }
    }
}
