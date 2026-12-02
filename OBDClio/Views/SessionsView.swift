import SwiftUI
import Charts
import MapKit

struct SessionsView: View {
    @EnvironmentObject private var manager: OBDManager
    @State private var sessions: [SessionMeta] = []

    var body: some View {
        NavigationStack {
            List {
                if manager.isRecording {
                    Section {
                        Label("Enregistrement en cours (\(manager.recordedRows) lignes)", systemImage: "record.circle")
                            .foregroundColor(.red)
                    }
                }
                if sessions.isEmpty {
                    EmptyStateView(icon: "map",
                                   title: "Aucun trajet",
                                   message: "Appuyez sur « Enregistrer » dans le tableau de bord pendant que vous roulez. Les fichiers CSV sont aussi visibles dans l'app Fichiers > Sur mon iPhone > OBD Clio > Trajets.")
                } else {
                    ForEach(sessions) { session in
                        NavigationLink {
                            SessionDetailView(meta: session)
                        } label: {
                            SessionRow(meta: session)
                        }
                    }
                    .onDelete(perform: delete)
                }
            }
            .darkListBackground()
            .navigationTitle("Trajets enregistrés")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear(perform: reload)
            .onChange(of: manager.sessionsVersion) { _ in reload() }
            .refreshable { reload() }
        }
    }

    private func reload() {
        let activeID = manager.activeSessionID
        sessions = SessionStore.list().filter { $0.id != activeID }
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets {
            SessionStore.delete(sessions[index])
        }
        sessions.remove(atOffsets: offsets)
    }
}

struct SessionRow: View {
    let meta: SessionMeta

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(meta.start.formatted(date: .abbreviated, time: .shortened))
                .font(.headline)
            HStack(spacing: 12) {
                Label(RecordCard.duration(meta.duration), systemImage: "clock")
                Label(SignalDef.number(meta.distanceKm, decimals: 1) + " km", systemImage: "road.lanes")
                if let consumption = meta.averageConsumption {
                    Label(SignalDef.number(consumption, decimals: 1) + " L/100", systemImage: "fuelpump")
                }
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Détail d'un trajet

struct SessionDetailView: View {
    let meta: SessionMeta
    @State private var data: SessionData?
    @State private var loading = true
    @State private var selectedColumn = 0

    var body: some View {
        List {
            Section("Résumé") {
                InfoRow(label: "Début", value: meta.start.formatted(date: .abbreviated, time: .standard))
                InfoRow(label: "Durée", value: RecordCard.duration(meta.duration))
                InfoRow(label: "Distance (OBD)", value: SignalDef.number(meta.distanceKm, decimals: 2) + " km")
                if let speed = meta.averageSpeed {
                    InfoRow(label: "Vitesse moyenne", value: SignalDef.number(speed, decimals: 0) + " km/h")
                }
                InfoRow(label: "Vitesse max.", value: SignalDef.number(meta.maxSpeed, decimals: 0) + " km/h")
                InfoRow(label: "Régime max.", value: SignalDef.number(meta.maxRPM, decimals: 0) + " tr/min")
                if let fuel = meta.fuelLiters {
                    InfoRow(label: "Carburant estimé", value: SignalDef.number(fuel, decimals: 2) + " L")
                }
                if let consumption = meta.averageConsumption {
                    InfoRow(label: "Consommation moyenne", value: SignalDef.number(consumption, decimals: 1) + " L/100 km")
                }
                if !meta.engineName.isEmpty {
                    InfoRow(label: "Moteur", value: meta.engineName)
                }
                InfoRow(label: "Fichier", value: "\(meta.id).csv (\(SessionStore.fileSize(meta)))")
            }

            Section {
                if loading {
                    HStack { Spacer(); ProgressView("Chargement…"); Spacer() }
                } else if let data = data, !data.plottableIndices.isEmpty {
                    Picker("Valeur", selection: $selectedColumn) {
                        ForEach(data.plottableIndices, id: \.self) { index in
                            Text(data.titles[index]).tag(index)
                        }
                    }
                    SessionChart(data: data, column: selectedColumn)
                        .frame(height: 240)
                    statsRow(data: data)
                } else {
                    Text("Aucune donnée exploitable dans ce fichier.")
                        .foregroundColor(.secondary)
                }
            } header: {
                Text("Graphique")
            }

            if let data = data, data.coordinates.count > 1 {
                Section("Parcours GPS") {
                    RouteMapView(coordinates: data.coordinates)
                        .frame(height: 260)
                        .listRowInsets(EdgeInsets())
                }
            }

            Section {
                ShareLink(item: SessionStore.csvURL(meta.id)) {
                    Label("Partager le fichier CSV", systemImage: "square.and.arrow.up")
                }
            } footer: {
                Text("Le CSV s'ouvre dans Excel, Numbers ou Google Sheets (format réglable dans Réglages).")
            }
        }
        .darkListBackground()
        .navigationTitle("Trajet")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let id = meta.id
            let loaded = await Task.detached(priority: .userInitiated) { SessionData.load(id: id) }.value
            data = loaded
            if let loaded = loaded {
                let preferred = ["Régime moteur (tr/min)", "Vitesse du véhicule (km/h)"]
                selectedColumn = preferred.compactMap { loaded.titles.firstIndex(of: $0) }.first
                    ?? loaded.plottableIndices.first ?? 0
            }
            loading = false
        }
    }

    private func statsRow(data: SessionData) -> some View {
        let values = selectedColumn < data.columns.count ? data.columns[selectedColumn].compactMap { $0 } : []
        let minimum = values.min()
        let maximum = values.max()
        let average = values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        return HStack {
            stat("Min", minimum)
            stat("Moy", average)
            stat("Max", maximum)
        }
    }

    private func stat(_ title: String, _ value: Double?) -> some View {
        VStack {
            Text(title).font(.caption2).foregroundColor(.secondary)
            Text(value.map { SignalDef.number($0, decimals: 2) } ?? "—")
                .font(.system(.subheadline, design: .rounded))
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity)
    }
}

struct ChartPoint: Identifiable {
    let id: Int
    let time: Double
    let value: Double
}

struct SessionChart: View {
    let data: SessionData
    let column: Int

    private var points: [ChartPoint] {
        guard column < data.columns.count else { return [] }
        let series = data.columns[column]
        let count = min(series.count, data.times.count)
        guard count > 0 else { return [] }
        // Réduction à ~600 points pour garder un affichage fluide.
        let step = max(1, count / 600)
        var result: [ChartPoint] = []
        var index = 0
        while index < count {
            if let value = series[index] {
                result.append(ChartPoint(id: index, time: data.times[index] / 60, value: value))
            }
            index += step
        }
        return result
    }

    var body: some View {
        Chart(points) { point in
            LineMark(x: .value("Temps (min)", point.time), y: .value("Valeur", point.value))
                .foregroundStyle(Theme.accent)
                .interpolationMethod(.linear)
        }
        .chartXAxisLabel("minutes")
    }
}

/// Carte du parcours (MapKit, compatible iOS 16).
struct RouteMapView: UIViewRepresentable {
    let coordinates: [CLLocationCoordinate2D]

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.overrideUserInterfaceStyle = .dark
        map.isRotateEnabled = false
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        map.removeOverlays(map.overlays)
        guard coordinates.count > 1 else { return }
        let line = MKPolyline(coordinates: coordinates, count: coordinates.count)
        map.addOverlay(line)
        map.setVisibleMapRect(line.boundingMapRect, edgePadding: UIEdgeInsets(top: 24, left: 24, bottom: 24, right: 24), animated: false)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = UIColor(red: 1.0, green: 0.74, blue: 0.05, alpha: 1)
            renderer.lineWidth = 4
            return renderer
        }
    }
}
