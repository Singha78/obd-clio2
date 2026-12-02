import SwiftUI

// MARK: - Jauge circulaire

struct RoundGauge: View {
    let title: String
    let value: Double?
    let unit: String
    let maxValue: Double
    var redFrom: Double?
    var decimals: Int = 0

    private var fraction: Double {
        guard let value = value, maxValue > 0 else { return 0 }
        return min(1, max(0, value / maxValue))
    }

    private var arcColor: Color {
        if let red = redFrom, let value = value, value >= red { return .red }
        return Theme.accent
    }

    var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(Color.white.opacity(0.08), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(135))
            if let red = redFrom, red < maxValue, maxValue > 0 {
                Circle()
                    .trim(from: 0.75 * red / maxValue, to: 0.75)
                    .stroke(Color.red.opacity(0.35), style: StrokeStyle(lineWidth: 12, lineCap: .butt))
                    .rotationEffect(.degrees(135))
            }
            Circle()
                .trim(from: 0, to: 0.75 * fraction)
                .stroke(arcColor, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(135))
                .animation(.easeOut(duration: 0.25), value: fraction)
            VStack(spacing: 0) {
                Text(value.map { SignalDef.number($0, decimals: decimals) } ?? "—")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Text(unit)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Text(title)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 22)
        }
        .aspectRatio(1, contentMode: .fit)
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.card))
    }
}

// MARK: - Mini-courbe

struct Sparkline: View {
    let values: [Double]
    var color: Color = Theme.accent

    var body: some View {
        GeometryReader { geometry in
            Path { path in
                guard values.count > 1, let low = values.min(), let high = values.max() else { return }
                let span = max(high - low, abs(high) * 0.02, 0.0001)
                let width = geometry.size.width
                let height = geometry.size.height
                for (index, value) in values.enumerated() {
                    let x = width * CGFloat(index) / CGFloat(values.count - 1)
                    let y = height - height * CGFloat((value - low) / span)
                    if index == 0 {
                        path.move(to: CGPoint(x: x, y: y))
                    } else {
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                }
            }
            .stroke(color.opacity(0.85), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
    }
}

// MARK: - Tuile de valeur

struct ValueTile: View {
    @EnvironmentObject private var manager: OBDManager
    let signal: SignalDef

    var body: some View {
        let value = manager.value(signal.id)
        let fresh = manager.isFresh(signal.id)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(signal.shortName)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if signal.pid == nil {
                    Image(systemName: "function")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value.map { signal.format($0) } ?? "—")
                    .font(.system(size: signal.isEnumerated ? 15 : 28, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(signal.isEnumerated ? 3 : 1)
                    .minimumScaleFactor(0.5)
                if !signal.isEnumerated && !signal.unit.isEmpty {
                    Text(signal.unit)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Spacer(minLength: 0)
            if !signal.isEnumerated {
                Sparkline(values: manager.history[signal.id] ?? [])
                    .frame(height: 22)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        .opacity(value == nil || fresh ? 1 : 0.45)
    }
}

// MARK: - Bandeau de connexion

struct ConnectionBanner: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings
    @Binding var showConnection: Bool

    var body: some View {
        Button {
            showConnection = true
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(manager.state.color.opacity(0.2)).frame(width: 38, height: 38)
                    if manager.state.isBusy {
                        ProgressView().tint(manager.state.color)
                    } else {
                        Image(systemName: settings.connectionType.icon)
                            .foregroundColor(manager.state.color)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(manager.state.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                if let voltage = manager.value(Computed.battery) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text(SignalDef.number(voltage, decimals: 1) + " V")
                            .font(.system(.headline, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(voltageColor(voltage))
                        Text("batterie")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
        }
        .buttonStyle(.plain)
    }

    private var subtitle: String {
        switch manager.state {
        case .connected:
            var parts = [manager.info.protocolInfo.name]
            if manager.requestsPerSecond > 0 {
                parts.append(SignalDef.number(manager.requestsPerSecond, decimals: 1) + " mesures/s")
            }
            return parts.joined(separator: " · ")
        case .idle:
            return "Touchez pour vous connecter (\(settings.connectionType.rawValue))"
        default:
            return manager.state.detail ?? ""
        }
    }

    private func voltageColor(_ v: Double) -> Color {
        if v < 11.8 { return .red }
        if v < 12.3 || v > 14.8 { return .orange }
        return .green
    }
}

// MARK: - Carte d'enregistrement

struct RecordCard: View {
    @EnvironmentObject private var manager: OBDManager
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Button {
                    if manager.isRecording { manager.stopRecording() } else { manager.startRecording() }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: manager.isRecording ? "stop.fill" : "record.circle")
                        Text(manager.isRecording ? "Arrêter" : "Enregistrer")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(manager.isRecording ? Color.red : Theme.accent))
                    .foregroundColor(manager.isRecording ? .white : .black)
                }
                .disabled(!manager.state.isConnected && !manager.isRecording)
                .opacity(!manager.state.isConnected && !manager.isRecording ? 0.4 : 1)

                if manager.isRecording, let start = manager.recordingStart {
                    TimelineView(.periodic(from: start, by: 1)) { context in
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(Self.duration(context.date.timeIntervalSince(start)))
                                .font(.system(.title3, design: .monospaced))
                                .foregroundColor(.red)
                            Text("\(manager.recordedRows) lignes")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                    }
                    .frame(minWidth: 92)
                }
            }
            HStack {
                tripItem(title: "Distance", value: SignalDef.number(manager.trip.distanceKm, decimals: 1), unit: "km")
                Divider().frame(height: 28)
                tripItem(title: "Conso moy.", value: manager.trip.averageLitersPer100.map { SignalDef.number($0, decimals: 1) } ?? "—", unit: "L/100")
                Divider().frame(height: 28)
                tripItem(title: "Conso inst.", value: instantConsumption, unit: instantUnit)
                Divider().frame(height: 28)
                tripItem(title: "Vit. max", value: SignalDef.number(manager.trip.maxSpeed, decimals: 0), unit: "km/h")
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Theme.card))
    }

    private var instantConsumption: String {
        if let per100 = manager.value(Computed.fuelPer100) { return SignalDef.number(per100, decimals: 1) }
        if let rate = manager.value(Computed.fuelRate) { return SignalDef.number(rate, decimals: 1) }
        return "—"
    }

    private var instantUnit: String {
        manager.value(Computed.fuelPer100) != nil ? "L/100" : "L/h"
    }

    private func tripItem(title: String, value: String, unit: String) -> some View {
        VStack(spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(.subheadline, design: .rounded))
                    .fontWeight(.semibold)
                    .monospacedDigit()
                Text(unit)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    static func duration(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

// MARK: - Divers

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 42))
                .foregroundColor(.secondary)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity)
    }
}

struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundColor(.secondary)
            Spacer(minLength: 16)
            Text(value)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}

extension View {
    /// Fond noir pour les listes / formulaires.
    func darkListBackground() -> some View {
        self.scrollContentBackground(.hidden).background(Theme.background)
    }
}
