import Foundation

/// Choisit le prochain PID à interroger : les PID rapides plus souvent que les lents.
/// Période : 1 = à chaque tour, 3 = normal, 10 = lent, 0 = une seule fois, < 0 = désactivé.
struct PollScheduler {
    private(set) var tick = 0
    private var last: [UInt8: Int] = [:]
    private var doneOnce: Set<UInt8> = []

    mutating func reset() {
        tick = 0
        last = [:]
        doneOnce = []
    }

    mutating func next(periods: [UInt8: Int]) -> UInt8? {
        tick += 1
        let pendingOnce = periods.filter { $0.value == 0 && !doneOnce.contains($0.key) }.keys
        if let once = pendingOnce.min() {
            doneOnce.insert(once)
            last[once] = tick
            return once
        }
        var best: UInt8?
        var bestScore = 0.0
        for pid in periods.keys.sorted() {
            guard let period = periods[pid], period > 0 else { continue }
            let lastTick = last[pid] ?? Int.min / 2
            let score = Double(tick - lastTick) / Double(period)
            if best == nil || score > bestScore {
                best = pid
                bestScore = score
            }
        }
        if let pid = best { last[pid] = tick }
        return best
    }
}

/// Ordinateur de bord : distance, carburant consommé, maxima.
struct TripComputer {
    private(set) var distanceKm = 0.0
    private(set) var fuelLiters = 0.0
    private(set) var maxSpeed = 0.0
    private(set) var maxRPM = 0.0
    private(set) var drivingSeconds = 0.0
    private(set) var fuelKnown = false
    private var lastUpdate: Date?

    mutating func reset() {
        self = TripComputer()
    }

    mutating func update(at date: Date, speedKmh: Double?, rpm: Double?, fuelRateLH: Double?) {
        defer { lastUpdate = date }
        guard let previous = lastUpdate else { return }
        let dt = date.timeIntervalSince(previous)
        guard dt > 0, dt < 5 else { return } // trou de données : on n'extrapole pas
        if let speed = speedKmh {
            distanceKm += speed * dt / 3600
            maxSpeed = max(maxSpeed, speed)
            if speed > 1 { drivingSeconds += dt }
        }
        if let engineSpeed = rpm { maxRPM = max(maxRPM, engineSpeed) }
        if let rate = fuelRateLH {
            fuelLiters += rate * dt / 3600
            fuelKnown = true
        }
    }

    var averageLitersPer100: Double? {
        guard fuelKnown, distanceKm > 0.3 else { return nil }
        return fuelLiters / distanceKm * 100
    }

    var averageSpeed: Double? {
        guard drivingSeconds > 10 else { return nil }
        return distanceKm / (drivingSeconds / 3600)
    }
}
