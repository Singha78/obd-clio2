import Foundation

enum FuelKind: String {
    case petrol = "Essence"
    case diesel = "Diesel"
}

/// Motorisations de la Renault Clio 2 (1998-2012, y compris Clio Campus).
struct EngineProfile: Identifiable, Hashable {
    let id: String
    let name: String
    let code: String
    let displacementL: Double
    let fuel: FuelKind
    let redline: Double
    let defaultVE: Double      // rendement volumétrique moyen utilisé pour estimer la consommation
    let note: String

    static let clio2: [EngineProfile] = [
        EngineProfile(id: "D7F", name: "1.2 8V (58-60 ch)", code: "D7F", displacementL: 1.149, fuel: .petrol,
                      redline: 6000, defaultVE: 0.80, note: "Injection multipoint, capteur de pression collecteur (MAP)."),
        EngineProfile(id: "D4F", name: "1.2 16V (75 ch)", code: "D4F", displacementL: 1.149, fuel: .petrol,
                      redline: 6500, defaultVE: 0.85, note: "Bobines crayon : défaut de ratés fréquent."),
        EngineProfile(id: "E7J", name: "1.4 8V (75 ch)", code: "E7J / K7J", displacementL: 1.390, fuel: .petrol,
                      redline: 6000, defaultVE: 0.80, note: "Injection multipoint, capteur MAP."),
        EngineProfile(id: "K4J", name: "1.4 16V (95-98 ch)", code: "K4J", displacementL: 1.390, fuel: .petrol,
                      redline: 6500, defaultVE: 0.85, note: "Injection multipoint, capteur MAP."),
        EngineProfile(id: "K7M", name: "1.6 8V (90 ch)", code: "K7M", displacementL: 1.598, fuel: .petrol,
                      redline: 6000, defaultVE: 0.80, note: "Injection multipoint, capteur MAP."),
        EngineProfile(id: "K4M", name: "1.6 16V (107-110 ch)", code: "K4M", displacementL: 1.598, fuel: .petrol,
                      redline: 6800, defaultVE: 0.85, note: "Injection multipoint, capteur MAP."),
        EngineProfile(id: "F4R", name: "2.0 16V RS (169-182 ch)", code: "F4R", displacementL: 1.998, fuel: .petrol,
                      redline: 7300, defaultVE: 0.88, note: "Clio RS."),
        EngineProfile(id: "L7X", name: "3.0 V6 24V (226-255 ch)", code: "L7X", displacementL: 2.946, fuel: .petrol,
                      redline: 7000, defaultVE: 0.88, note: "Clio V6 : deux bancs de cylindres."),
        EngineProfile(id: "K9K", name: "1.5 dCi (65-105 ch)", code: "K9K", displacementL: 1.461, fuel: .diesel,
                      redline: 5000, defaultVE: 0.90, note: "Common rail Delphi. Consommation estimée seulement si le calculateur fournit le débit carburant."),
        EngineProfile(id: "F9Q", name: "1.9 dTi / dCi (80 ch)", code: "F9Q", displacementL: 1.870, fuel: .diesel,
                      redline: 5000, defaultVE: 0.90, note: "Diesel turbo."),
        EngineProfile(id: "F8Q", name: "1.9 D (64 ch)", code: "F8Q", displacementL: 1.870, fuel: .diesel,
                      redline: 5000, defaultVE: 0.85, note: "Diesel atmosphérique."),
        EngineProfile(id: "CUSTOM", name: "Autre moteur (personnalisé)", code: "—", displacementL: 1.4, fuel: .petrol,
                      redline: 6500, defaultVE: 0.85, note: "Cylindrée et carburant réglables.")
    ]

    static func find(_ id: String) -> EngineProfile {
        clio2.first(where: { $0.id == id }) ?? clio2[1]
    }
}

/// Estimation de la consommation à partir des données OBD.
enum FuelEstimator {
    static let petrolDensity = 745.0   // g/L
    static let dieselDensity = 832.0   // g/L
    static let stoichPetrol = 14.7

    /// Débit de carburant en L/h, ou nil si non calculable.
    /// - values : dernières valeurs connues (identifiants de signaux).
    static func fuelRateLH(values: [String: Double], fuel: FuelKind, displacementL: Double, ve: Double) -> Double? {
        // 1) Débit direct fourni par le calculateur (rare sur Clio 2)
        if let direct = values["5E"] { return max(0, direct) }

        guard fuel == .petrol else { return nil }
        guard let rpm = values["0C"] else { return nil }
        if rpm < 100 { return 0 }

        // 2) Débit d'air : débitmètre si présent, sinon méthode « speed-density » (MAP + T° air + régime)
        var maf: Double?
        if let measured = values["10"] {
            maf = measured
        } else if let map = values["0B"] {
            let iat = values["0F"] ?? 25
            let kelvin = iat + 273.15
            let density = map * 1000 / (287.05 * kelvin)                 // kg/m³
            let volumeFlow = displacementL / 1000 * rpm / 120 * ve         // m³/s (moteur 4 temps)
            maf = density * volumeFlow * 1000                              // g/s
        }
        guard let airFlow = maf else { return nil }

        // 3) Coupure d'injection en décélération : boucle ouverte + faible dépression collecteur
        let status = values["03"].map { Int($0) }
        let lowMAP = (values["0B"] ?? 100) < 30
        if rpm > 1200 && lowMAP && (status == nil || status == 4) {
            return 0
        }

        // 4) Enrichissement pleine charge
        var afr = stoichPetrol
        if status == 4, let load = values["04"], load > 70 { afr = 12.8 }
        if let lambda = values["44"], lambda > 0.5, lambda < 1.5 { afr = stoichPetrol * lambda }

        let fuelGramsPerSecond = airFlow / afr
        return fuelGramsPerSecond / petrolDensity * 3600
    }

    /// Consommation instantanée en L/100 km (nil à l'arrêt).
    static func litersPer100(rateLH: Double?, speedKmh: Double?) -> Double? {
        guard let rate = rateLH, let speed = speedKmh, speed >= 5 else { return nil }
        return min(99, rate / speed * 100)
    }
}
