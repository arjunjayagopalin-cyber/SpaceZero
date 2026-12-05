import Foundation
import SwiftUI

/// Genuine orbital mechanics and astrophysics used across the interface.
/// Planetary positions follow JPL's approximate Keplerian elements
/// (ssd.jpl.nasa.gov/planets/approx_pos.html, valid 1800–2050).
public enum Astronomy {
    public static let auKM = 149_597_870.7
    public static let lunarDistanceKM = 384_400.0
    public static let parsecKM = 3.085_677_581e13
    public static let solarMassKG = 1.988_47e30
    public static let gravitationalConstant = 6.6743e-11
    public static let speedOfLightKMS = 299_792.458
    public static let julianDateAt1970 = 2_440_587.5
    public static let j2000 = 2_451_545.0

    // MARK: Time

    public static func julianDate(_ date: Date) -> Double {
        date.timeIntervalSince1970 / 86_400.0 + julianDateAt1970
    }

    public static func date(julianDate: Double) -> Date {
        Date(timeIntervalSince1970: (julianDate - julianDateAt1970) * 86_400.0)
    }

    // MARK: Kepler

    /// Solves Kepler's equation M = E − e·sin E by Newton–Raphson.
    public static func eccentricAnomaly(meanAnomalyDegrees M: Double, eccentricity e: Double) -> Double {
        let m = M * .pi / 180
        var E = e < 0.8 ? m : Double.pi
        for _ in 0..<12 {
            let f = E - e * sin(E) - m
            let fp = 1 - e * cos(E)
            let step = f / fp
            E -= step
            if abs(step) < 1e-12 { break }
        }
        return E
    }

    /// Heliocentric ecliptic position in AU from classical elements at a Julian date.
    public static func position(
        semiMajorAxisAU a: Double,
        eccentricity e: Double,
        inclinationDeg i: Double,
        ascendingNodeDeg node: Double,
        argumentOfPerihelionDeg peri: Double,
        meanAnomalyDeg M: Double
    ) -> (x: Double, y: Double, z: Double) {
        let E = eccentricAnomaly(meanAnomalyDegrees: M, eccentricity: e)
        let xp = a * (cos(E) - e)
        let yp = a * sqrt(max(0, 1 - e * e)) * sin(E)

        let (si, ci) = (sin(i * .pi / 180), cos(i * .pi / 180))
        let (sn, cn) = (sin(node * .pi / 180), cos(node * .pi / 180))
        let (sw, cw) = (sin(peri * .pi / 180), cos(peri * .pi / 180))

        let x = (cw * cn - sw * sn * ci) * xp + (-sw * cn - cw * sn * ci) * yp
        let y = (cw * sn + sw * cn * ci) * xp + (-sw * sn + cw * cn * ci) * yp
        let z = (sw * si) * xp + (cw * si) * yp
        return (x, y, z)
    }

    /// Positions of the eight planets and Pluto at a given instant.
    public static func planetaryPositions(at date: Date = Date()) -> [PlanetPosition] {
        planetCatalog.map { planet in
            let vector = position(for: planet.elements, at: date)
            return PlanetPosition(
                name: planet.name,
                xAU: vector.x,
                yAU: vector.y,
                zAU: vector.z,
                distanceAU: sqrt(vector.x * vector.x + vector.y * vector.y + vector.z * vector.z),
                longitudeDeg: normalizedDegrees(atan2(vector.y, vector.x) * 180 / .pi)
            )
        }
    }

    public static func position(for elements: PlanetElements, at date: Date) -> (x: Double, y: Double, z: Double) {
        let T = (julianDate(date) - j2000) / 36_525.0
        let a = elements.a + elements.aRate * T
        let e = elements.e + elements.eRate * T
        let i = elements.i + elements.iRate * T
        let L = elements.meanLongitude + elements.meanLongitudeRate * T
        let longPeri = elements.longitudeOfPerihelion + elements.perihelionRate * T
        let node = elements.longitudeOfNode + elements.nodeRate * T
        let M = normalizedDegrees(L - longPeri)
        let w = longPeri - node
        return position(semiMajorAxisAU: a, eccentricity: e, inclinationDeg: i, ascendingNodeDeg: node, argumentOfPerihelionDeg: w, meanAnomalyDeg: M)
    }

    /// Samples a full orbit for drawing, using elements at the given instant.
    public static func orbitPath(for elements: PlanetElements, at date: Date, samples: Int = 160) -> [(x: Double, y: Double)] {
        let T = (julianDate(date) - j2000) / 36_525.0
        let a = elements.a + elements.aRate * T
        let e = elements.e + elements.eRate * T
        let i = elements.i + elements.iRate * T
        let longPeri = elements.longitudeOfPerihelion + elements.perihelionRate * T
        let node = elements.longitudeOfNode + elements.nodeRate * T
        let peri = longPeri - node

        return (0...samples).map { index in
            let E = 2 * Double.pi * Double(index) / Double(samples)
            let vector = position(
                semiMajorAxisAU: a,
                eccentricity: e,
                inclinationDeg: i,
                ascendingNodeDeg: node,
                argumentOfPerihelionDeg: peri,
                meanAnomalyDeg: E * 180 / .pi - e * sin(E) * 180 / .pi
            )
            return (vector.x, vector.y)
        }
    }

    /// Position of a small body from JPL SBDB elements at a given instant.
    public static func position(for orbit: OrbitElements, at date: Date = Date()) -> (x: Double, y: Double, z: Double) {
        let jd = julianDate(date)
        let meanMotion = 0.985_607_668_6 / pow(max(orbit.semiMajorAxisAU, 0.0001), 1.5)
        let M: Double
        if let tp = orbit.perihelionJulianDate {
            M = meanMotion * (jd - tp)
        } else {
            M = orbit.meanAnomalyDeg + meanMotion * (jd - orbit.epochJulianDate)
        }
        return position(
            semiMajorAxisAU: orbit.semiMajorAxisAU,
            eccentricity: orbit.eccentricity,
            inclinationDeg: orbit.inclinationDeg,
            ascendingNodeDeg: orbit.ascendingNodeDeg,
            argumentOfPerihelionDeg: orbit.argumentOfPerihelionDeg,
            meanAnomalyDeg: normalizedDegrees(M)
        )
    }

    public static func orbitPath(for orbit: OrbitElements, samples: Int = 180) -> [(x: Double, y: Double)] {
        (0...samples).map { index in
            let E = 2 * Double.pi * Double(index) / Double(samples)
            let M = E * 180 / .pi - orbit.eccentricity * sin(E) * 180 / .pi
            let vector = position(
                semiMajorAxisAU: orbit.semiMajorAxisAU,
                eccentricity: orbit.eccentricity,
                inclinationDeg: orbit.inclinationDeg,
                ascendingNodeDeg: orbit.ascendingNodeDeg,
                argumentOfPerihelionDeg: orbit.argumentOfPerihelionDeg,
                meanAnomalyDeg: M
            )
            return (vector.x, vector.y)
        }
    }

    public static func normalizedDegrees(_ value: Double) -> Double {
        var result = value.truncatingRemainder(dividingBy: 360)
        if result < 0 { result += 360 }
        return result
    }

    // MARK: Black hole physics

    /// Schwarzschild radius in kilometres for a mass in solar masses.
    public static func schwarzschildRadiusKM(massSolar: Double) -> Double {
        let mass = massSolar * solarMassKG
        return 2 * gravitationalConstant * mass / pow(speedOfLightKMS * 1000, 2) / 1000
    }

    /// Apparent shadow diameter in microarcseconds: 2b/d with b = 3√3 GM/c².
    public static func shadowDiameterMicroarcseconds(massSolar: Double, distanceParsec: Double) -> Double {
        guard massSolar > 0, distanceParsec > 0 else { return 0 }
        let gravitationalRadiusKM = gravitationalConstant * massSolar * solarMassKG / pow(speedOfLightKMS * 1000, 2) / 1000
        let impactParameterKM = 3 * sqrt(3.0) * gravitationalRadiusKM
        let distanceKM = distanceParsec * parsecKM
        let radians = 2 * impactParameterKM / distanceKM
        return radians * 206_264.806_247 * 1_000_000
    }

    /// Innermost stable circular orbit in gravitational radii (GM/c²) for a Kerr spin.
    public static func iscoGravitationalRadii(spin: Double) -> Double {
        let a = min(abs(spin), 0.998)
        let z1 = 1 + pow(1 - a * a, 1.0 / 3.0) * (pow(1 + a, 1.0 / 3.0) + pow(1 - a, 1.0 / 3.0))
        let z2 = sqrt(3 * a * a + z1 * z1)
        let sign = spin >= 0 ? 1.0 : -1.0
        return 3 + z2 - sign * sqrt((3 - z1) * (3 + z1 + 2 * z2))
    }

    public static func iscoKM(massSolar: Double, spin: Double) -> Double {
        iscoGravitationalRadii(spin: spin) * 1.476_625_61 * massSolar
    }

    /// Hawking temperature in kelvin.
    public static func hawkingTemperatureKelvin(massSolar: Double) -> Double {
        guard massSolar > 0 else { return 0 }
        return 6.169e-8 / massSolar
    }

    /// Eddington luminosity in watts.
    public static func eddingtonLuminosityWatts(massSolar: Double) -> Double {
        1.26e31 * massSolar
    }

    public static func lightTravelMinutes(distanceAU: Double) -> Double {
        distanceAU * auKM / speedOfLightKMS / 60
    }

    // MARK: Small bodies and space weather

    /// Approximate diameter in kilometres from absolute magnitude H, assuming albedo.
    public static func diameterKM(absoluteMagnitude h: Double, albedo: Double = 0.14) -> Double {
        1329.0 / sqrt(albedo) * pow(10, -h / 5.0)
    }

    /// GOES X-ray flare classification from peak flux in W/m².
    public static func flareClass(flux: Double) -> String {
        let (prefix, base): (String, Double)
        switch flux {
        case 1e-4...: (prefix, base) = ("X", 1e-4)
        case 1e-5...: (prefix, base) = ("M", 1e-5)
        case 1e-6...: (prefix, base) = ("C", 1e-6)
        case 1e-7...: (prefix, base) = ("B", 1e-7)
        default: (prefix, base) = ("A", 1e-8)
        }
        let magnitude = min(max(flux / base, 1), 9.9)
        return prefix + String(format: "%.1f", magnitude)
    }

    public static func gScale(kp: Double) -> Int {
        switch kp {
        case 9...: return 5
        case 8...: return 4
        case 7...: return 3
        case 6...: return 2
        case 5...: return 1
        default: return 0
        }
    }

    public static func solarWindRegime(speed: Double) -> String {
        switch speed {
        case 700...: return "Fast stream"
        case 500..<700: return "Elevated"
        default: return "Nominal"
        }
    }

    // MARK: Planet table

    public static let planetCatalog: [PlanetInfo] = [
        PlanetInfo(
            name: "Mercury", color: Brand.outline, diameterKM: 4_879, moons: 0,
            dayLength: "58.6 d", yearLength: "88.0 d", meanTemperature: "167 °C",
            fact: "Smallest planet; a day on Mercury lasts two-thirds of its year.",
            elements: PlanetElements(name: "Mercury", a: 0.38709927, e: 0.20563593, i: 7.00497902, meanLongitude: 252.25032350, longitudeOfPerihelion: 77.45779628, longitudeOfNode: 48.33076593,
                                     aRate: 0.00000037, eRate: 0.00001906, iRate: -0.00594749, meanLongitudeRate: 149472.67411175, perihelionRate: 0.16047689, nodeRate: -0.12534081)
        ),
        PlanetInfo(
            name: "Venus", color: Color(hex: 0xD8B47A), diameterKM: 12_104, moons: 0,
            dayLength: "243 d retrograde", yearLength: "224.7 d", meanTemperature: "464 °C",
            fact: "Runaway greenhouse atmosphere with 92 bar surface pressure.",
            elements: PlanetElements(name: "Venus", a: 0.72333566, e: 0.00677672, i: 3.39467605, meanLongitude: 181.97909950, longitudeOfPerihelion: 131.60246718, longitudeOfNode: 76.67984255,
                                     aRate: 0.00000390, eRate: -0.00004107, iRate: -0.00078890, meanLongitudeRate: 58517.81538729, perihelionRate: 0.00268329, nodeRate: -0.27769418)
        ),
        PlanetInfo(
            name: "Earth", color: Brand.electricBlue, diameterKM: 12_742, moons: 1,
            dayLength: "23.93 h", yearLength: "365.25 d", meanTemperature: "15 °C",
            fact: "The only world with liquid surface oceans and a known biosphere.",
            elements: PlanetElements(name: "Earth", a: 1.00000261, e: 0.01671123, i: -0.00001531, meanLongitude: 100.46457166, longitudeOfPerihelion: 102.93768193, longitudeOfNode: 0,
                                     aRate: 0.00000562, eRate: -0.00004392, iRate: -0.01294668, meanLongitudeRate: 35999.37244981, perihelionRate: 0.32327364, nodeRate: 0)
        ),
        PlanetInfo(
            name: "Mars", color: Brand.neoOrange, diameterKM: 6_779, moons: 2,
            dayLength: "24.62 h", yearLength: "687.0 d", meanTemperature: "−63 °C",
            fact: "Home to Olympus Mons, the tallest volcano in the solar system.",
            elements: PlanetElements(name: "Mars", a: 1.52371034, e: 0.09339410, i: 1.84969142, meanLongitude: -4.55343205, longitudeOfPerihelion: -23.94362959, longitudeOfNode: 49.55953891,
                                     aRate: 0.00001847, eRate: 0.00007882, iRate: -0.00813131, meanLongitudeRate: 19140.30268499, perihelionRate: 0.44441088, nodeRate: -0.29257343)
        ),
        PlanetInfo(
            name: "Jupiter", color: Color(hex: 0xD9A978), diameterKM: 139_820, moons: 95,
            dayLength: "9.93 h", yearLength: "11.86 y", meanTemperature: "−108 °C",
            fact: "Its Great Red Spot is a storm wider than Earth.",
            elements: PlanetElements(name: "Jupiter", a: 5.20288700, e: 0.04838624, i: 1.30439695, meanLongitude: 34.39644051, longitudeOfPerihelion: 14.72847983, longitudeOfNode: 100.47390909,
                                     aRate: -0.00011607, eRate: -0.00013253, iRate: -0.00183714, meanLongitudeRate: 3034.74612775, perihelionRate: 0.21252668, nodeRate: 0.20469106)
        ),
        PlanetInfo(
            name: "Saturn", color: Color(hex: 0xE3D2A6), diameterKM: 116_460, moons: 146,
            dayLength: "10.66 h", yearLength: "29.45 y", meanTemperature: "−139 °C",
            fact: "Its rings span 280,000 km but are only tens of metres thick.",
            elements: PlanetElements(name: "Saturn", a: 9.53667594, e: 0.05386179, i: 2.48599187, meanLongitude: 49.95424423, longitudeOfPerihelion: 92.59887831, longitudeOfNode: 113.66242448,
                                     aRate: -0.00125060, eRate: -0.00050991, iRate: 0.00193609, meanLongitudeRate: 1222.49362201, perihelionRate: -0.41897216, nodeRate: -0.28867794)
        ),
        PlanetInfo(
            name: "Uranus", color: Color(hex: 0x9FD8DB), diameterKM: 50_724, moons: 28,
            dayLength: "17.24 h", yearLength: "84.0 y", meanTemperature: "−197 °C",
            fact: "Rotates on its side, producing 21-year-long polar days.",
            elements: PlanetElements(name: "Uranus", a: 19.18916464, e: 0.04725744, i: 0.77263783, meanLongitude: 313.23810451, longitudeOfPerihelion: 170.95427630, longitudeOfNode: 74.01692503,
                                     aRate: -0.00196176, eRate: -0.00004397, iRate: -0.00242939, meanLongitudeRate: 428.48202785, perihelionRate: 0.40805281, nodeRate: 0.04240589)
        ),
        PlanetInfo(
            name: "Neptune", color: Color(hex: 0x6F8CFF), diameterKM: 49_244, moons: 16,
            dayLength: "16.11 h", yearLength: "164.8 y", meanTemperature: "−201 °C",
            fact: "Supersonic winds reach 2,100 km/h in its deep blue atmosphere.",
            elements: PlanetElements(name: "Neptune", a: 30.06992276, e: 0.00859048, i: 1.77004347, meanLongitude: -55.12002969, longitudeOfPerihelion: 44.96476227, longitudeOfNode: 131.78422574,
                                     aRate: 0.00026291, eRate: 0.00005105, iRate: 0.00035372, meanLongitudeRate: 218.45945325, perihelionRate: -0.32241464, nodeRate: -0.00508664)
        )
    ]
}
