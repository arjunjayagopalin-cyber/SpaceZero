import SwiftUI

public enum Catalog {
    // MARK: Black holes — published measurements, linked to the issuing observatory.

    public static let blackHoles: [BlackHole] = [
        BlackHole(
            id: "sgr-a",
            name: "Sagittarius A*",
            massSolar: 4.297e6,
            distanceParsec: 8_277,
            kind: "Supermassive",
            method: "Stellar orbits + EHT 1.3 mm VLBI",
            year: 2022,
            summary: "The supermassive black hole at the dynamical centre of the Milky Way. The Event Horizon Telescope resolved its photon ring at 1.3 mm, measuring a shadow of 51.8 ± 2.3 μas.",
            source: "EHT Collaboration",
            sourceURL: "https://eventhorizontelescope.org/blog/astronomers-reveal-first-image-black-hole-heart-our-galaxy"
        ),
        BlackHole(
            id: "m87",
            name: "M87*",
            massSolar: 6.5e9,
            distanceParsec: 16_800_000,
            kind: "Supermassive",
            method: "EHT 1.3 mm VLBI",
            year: 2019,
            summary: "The first black hole ever imaged. A 6.5-billion-solar-mass engine in the elliptical galaxy M87, with a ring diameter of about 42 μas and a relativistic jet extending 5,000 light-years.",
            source: "EHT Collaboration",
            sourceURL: "https://eventhorizontelescope.org/blog/first-image-black-hole"
        ),
        BlackHole(
            id: "cygnus-x1",
            name: "Cygnus X-1",
            massSolar: 21.2,
            distanceParsec: 2_220,
            kind: "Stellar-mass",
            method: "Radio parallax + dynamical mass",
            year: 2021,
            summary: "The first widely accepted black hole candidate. A 21-solar-mass accretor orbiting a blue supergiant, emitting a hard X-ray spectrum from its accretion flow.",
            source: "NASA / Chandra",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        ),
        BlackHole(
            id: "v404-cygni",
            name: "V404 Cygni",
            massSolar: 9.0,
            distanceParsec: 2_390,
            kind: "Stellar-mass",
            method: "X-ray timing + dynamical mass",
            year: 1989,
            summary: "A low-mass X-ray binary that erupts every few decades. Its 2015 outburst revealed relativistic jets wobbling on timescales of minutes.",
            source: "NASA / Swift",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        ),
        BlackHole(
            id: "lmc-x3",
            name: "LMC X-3",
            massSolar: 6.98,
            distanceParsec: 50_000,
            kind: "Stellar-mass",
            method: "Optical spectroscopy + dynamical mass",
            year: 1983,
            summary: "A persistent X-ray binary in the Large Magellanic Cloud and one of the first stellar-mass black holes with a secure dynamical mass measurement.",
            source: "NASA / ESA",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        ),
        BlackHole(
            id: "ngc4258",
            name: "NGC 4258",
            massSolar: 3.9e7,
            distanceParsec: 7_600_000,
            kind: "Supermassive",
            method: "Water maser disk kinematics",
            year: 1995,
            summary: "A warped molecular disk traced by water masers provides one of the most precise extragalactic black hole mass measurements and a geometric distance anchor.",
            source: "NASA / VLBA",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        ),
        BlackHole(
            id: "centaurus-a",
            name: "Centaurus A",
            massSolar: 5.5e7,
            distanceParsec: 3_800_000,
            kind: "Supermassive",
            method: "Stellar kinematics + gas dynamics",
            year: 2011,
            summary: "The nearest active radio galaxy. Its jet, launched by a 55-million-solar-mass black hole, is visible across radio, X-ray and gamma-ray bands.",
            source: "NASA / Chandra",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        ),
        BlackHole(
            id: "m31",
            name: "M31*",
            massSolar: 1.4e8,
            distanceParsec: 765_000,
            kind: "Supermassive",
            method: "Stellar kinematics (Hubble)",
            year: 2005,
            summary: "The dormant nucleus of the Andromeda galaxy. A compact, low-luminosity accreting black hole, the nearest supermassive black hole to the Milky Way.",
            source: "NASA / Hubble",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        ),
        BlackHole(
            id: "ton618",
            name: "TON 618",
            massSolar: 4.07e10,
            distanceParsec: 5_490_000_000,
            kind: "Ultramassive quasar",
            method: "C IV reverberation mapping (comoving distance)",
            year: 2015,
            summary: "One of the most massive black holes known, powering an extremely luminous quasar at redshift 2.219. Its shadow would span hundreds of microarcseconds even at cosmological distance.",
            source: "NASA / SDSS",
            sourceURL: "https://science.nasa.gov/universe/black-holes/"
        )
    ]

    public static func blackHole(id: String) -> BlackHole? {
        blackHoles.first { $0.id == id || $0.name.lowercased() == id.lowercased() }
    }

    // MARK: Missions — reference facts from the operating agencies.

    public static let missions: [MissionInfo] = [
        MissionInfo(
            id: "jwst",
            name: "James Webb Space Telescope",
            agency: "NASA / ESA / CSA",
            target: "Sun–Earth L2",
            launched: "2021-12-25",
            status: "Operational",
            summary: "6.5 m infrared observatory resolving the first galaxies and characterising exoplanet atmospheres from a halo orbit 1.5 million km from Earth.",
            url: "https://science.nasa.gov/mission/webb/"
        ),
        MissionInfo(
            id: "europa-clipper",
            name: "Europa Clipper",
            agency: "NASA",
            target: "Europa",
            launched: "2024-10-14",
            status: "Cruise · arrival 2030",
            summary: "A Mars–Earth gravity-assist cruise to Jupiter. Forty-nine flybys will assess Europa's ice shell and subsurface ocean habitability.",
            url: "https://science.nasa.gov/mission/europa-clipper/"
        ),
        MissionInfo(
            id: "perseverance",
            name: "Perseverance",
            agency: "NASA",
            target: "Jezero Crater, Mars",
            launched: "2020-07-30",
            status: "Surface operations",
            summary: "Astrobiology rover caching samples in Jezero Crater and flying the Ingenuity helicopter across the ancient river delta.",
            url: "https://science.nasa.gov/mission/mars-2020-perseverance/"
        ),
        MissionInfo(
            id: "parker",
            name: "Parker Solar Probe",
            agency: "NASA",
            target: "Solar corona",
            launched: "2018-08-12",
            status: "Operational",
            summary: "The fastest human-made object. Repeated perihelia inside 10 solar radii sample the corona and solar wind at its source.",
            url: "https://science.nasa.gov/mission/parker-solar-probe/"
        ),
        MissionInfo(
            id: "voyager-1",
            name: "Voyager 1",
            agency: "NASA",
            target: "Interstellar space",
            launched: "1977-09-05",
            status: "Interstellar",
            summary: "The most distant human-made object. Crossed the heliopause in 2012 and continues returning plasma and magnetic field measurements from the interstellar medium.",
            url: "https://science.nasa.gov/mission/voyager/"
        ),
        MissionInfo(
            id: "new-horizons",
            name: "New Horizons",
            agency: "NASA",
            target: "Kuiper Belt",
            launched: "2006-01-19",
            status: "Operational · Kuiper Belt",
            summary: "Flew past Pluto in 2015 and Arrokoth in 2019. Still surveying the outer solar system with the Long Range Reconnaissance Imager.",
            url: "https://science.nasa.gov/mission/new-horizons/"
        ),
        MissionInfo(
            id: "hubble",
            name: "Hubble Space Telescope",
            agency: "NASA / ESA",
            target: "Low Earth orbit",
            launched: "1990-04-24",
            status: "Operational",
            summary: "A 2.4 m optical and ultraviolet observatory that established the Hubble constant's precision and continues deep-field and exoplanet science.",
            url: "https://science.nasa.gov/mission/hubble/"
        ),
        MissionInfo(
            id: "lucy",
            name: "Lucy",
            agency: "NASA",
            target: "Jupiter Trojans",
            launched: "2021-10-16",
            status: "Cruise",
            summary: "The first mission to the Trojan asteroids, visiting seven ancient bodies that preserve the early solar system's volatile inventory.",
            url: "https://science.nasa.gov/mission/lucy/"
        )
    ]

    // MARK: Sources — every feed endpoint is free and keyless.

    public static let sources: [SourceDescriptor] = [
        SourceDescriptor(id: .swpcKp, name: "Planetary K index", agency: "NOAA SWPC", endpoint: "https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json", cadence: "5 min", license: "Public domain · US Government", category: "Space weather", detail: "Three-hour planetary Kp index derived from a global magnetometer network."),
        SourceDescriptor(id: .swpcWind, name: "Solar wind summary", agency: "NOAA SWPC", endpoint: "https://services.swpc.noaa.gov/products/summary/solar-wind-speed.json", cadence: "5 min", license: "Public domain · US Government", category: "Space weather", detail: "Real-time solar wind speed and interplanetary magnetic field Bz from L1 monitors."),
        SourceDescriptor(id: .swpcXray, name: "GOES X-ray flux", agency: "NOAA SWPC", endpoint: "https://services.swpc.noaa.gov/json/goes/primary/xrays-1-day.json", cadence: "5 min", license: "Public domain · US Government", category: "Solar flares", detail: "GOES 0.1–0.8 nm soft X-ray irradiance; flare classes are derived from peak flux."),
        SourceDescriptor(id: .swpcScales, name: "R/S/G scales", agency: "NOAA SWPC", endpoint: "https://services.swpc.noaa.gov/products/noaa-scales.json", cadence: "5 min", license: "Public domain · US Government", category: "Space weather", detail: "Current NOAA space weather scale levels for radio blackouts, radiation storms and geomagnetic storms."),
        SourceDescriptor(id: .swpcAlerts, name: "Alerts and warnings", agency: "NOAA SWPC", endpoint: "https://services.swpc.noaa.gov/products/alerts.json", cadence: "10 min", license: "Public domain · US Government", category: "Space weather", detail: "Official SWPC alert, warning and watch messages with issue times."),
        SourceDescriptor(id: .swpcProton, name: "GOES proton flux", agency: "NOAA SWPC", endpoint: "https://services.swpc.noaa.gov/json/goes/primary/integral-protons-6-hour.json", cadence: "5 min", license: "Public domain · US Government", category: "Radiation storms", detail: "GOES ≥10 MeV integral proton flux used for NOAA S-scale radiation storm alerts."),
        SourceDescriptor(id: .jplCad, name: "Close approach data", agency: "NASA JPL CNEOS", endpoint: "https://ssd-api.jpl.nasa.gov/cad.api", cadence: "60 min", license: "Public domain · NASA", category: "Near-Earth objects", detail: "Computed close approaches within 0.2 AU over the next 60 days, with nominal and min/max distances."),
        SourceDescriptor(id: .jplSentry, name: "Impact risk list", agency: "NASA JPL CNEOS", endpoint: "https://ssd-api.jpl.nasa.gov/sentry.api", cadence: "6 h", license: "Public domain · NASA", category: "Impact risk", detail: "Sentry impact probabilities, Palermo and Torino scale assessments for known asteroids."),
        SourceDescriptor(id: .jplScout, name: "Scout candidates", agency: "NASA JPL CNEOS", endpoint: "https://ssd-api.jpl.nasa.gov/scout.api", cadence: "30 min", license: "Public domain · NASA", category: "New objects", detail: "Recently discovered objects with JPL Scout's own MOID, arc and close-approach assessment."),
        SourceDescriptor(id: .jplFireball, name: "Fireball reports", agency: "NASA JPL CNEOS", endpoint: "https://ssd-api.jpl.nasa.gov/fireball.api", cadence: "6 h", license: "Public domain · NASA", category: "Atmospheric impacts", detail: "US Government sensor detections of atmospheric fireballs with radiated energy, location and altitude."),
        SourceDescriptor(id: .jplSbdb, name: "Small-body orbits", agency: "NASA JPL SBDB", endpoint: "https://ssd-api.jpl.nasa.gov/sbdb.api", cadence: "6 h", license: "Public domain · NASA", category: "Orbital elements", detail: "Osculating orbital elements used to place NEOs on the live orbital map."),
        SourceDescriptor(id: .launchLibrary, name: "Launch Library 2", agency: "The Space Devs", endpoint: "https://ll.thespacedevs.com/2.3.0/launches/upcoming/", cadence: "30 min", license: "CC BY 4.0 · open launch data", category: "Missions", detail: "Upcoming orbital launches with NET windows, providers, pads and mission descriptions."),
        SourceDescriptor(id: .arxiv, name: "astro-ph preprints", agency: "arXiv · Cornell", endpoint: "https://export.arxiv.org/api/query", cadence: "60 min", license: "CC BY / arXiv license", category: "Research", detail: "New astro-ph.HE, GA, EP and CO preprints sorted by submission date. Preprints are preliminary by definition."),
        SourceDescriptor(id: .arxivBlackHole, name: "Black hole preprints", agency: "arXiv · Cornell", endpoint: "https://export.arxiv.org/api/query", cadence: "60 min", license: "CC BY / arXiv license", category: "Black holes", detail: "Targeted full-text search for new black hole results, including EHT, accretion and gravitational-wave papers."),
        SourceDescriptor(id: .nasaNews, name: "NASA newsroom", agency: "NASA", endpoint: "https://www.nasa.gov/feed/", cadence: "30 min", license: "Public domain · NASA", category: "News", detail: "Official NASA news, image releases and mission updates, including APOD."),
        SourceDescriptor(id: .esaNews, name: "ESA top news", agency: "ESA", endpoint: "https://www.esa.int/rss/latest-news-homepage.rss", cadence: "30 min", license: "ESA terms · public news feed", category: "News", detail: "European Space Agency mission, science and exploration news from across its programmes."),
        SourceDescriptor(id: .esoNews, name: "ESO top news", agency: "ESO", endpoint: "https://www.eso.org/public/news/feed/", cadence: "30 min", license: "CC BY 4.0 · ESO", category: "News", detail: "European Southern Observatory releases from Paranal, La Silla and ALMA."),
        SourceDescriptor(id: .snapi, name: "Spaceflight News API", agency: "SNAPI", endpoint: "https://api.spaceflightnewsapi.net/v4/articles/", cadence: "30 min", license: "CC BY 4.0 · aggregator", category: "News", detail: "Multi-outlet spaceflight coverage, labelled secondary because it aggregates other publishers.", isSecondary: true),
        SourceDescriptor(id: .gracedb, name: "GraceDB superevents", agency: "LIGO–Virgo–KAGRA", endpoint: "https://gracedb.ligo.org/api/superevents/", cadence: "15 min", license: "LIGO Scientific Collaboration terms", category: "Gravitational waves", detail: "Production gravitational-wave superevents only. Simulated MDC candidates are excluded at the query boundary."),
        SourceDescriptor(id: .exoplanet, name: "Confirmed exoplanets", agency: "NASA Exoplanet Archive", endpoint: "https://exoplanetarchive.ipac.caltech.edu/TAP/sync", cadence: "6 h", license: "Public domain · NASA", category: "Research", detail: "A count of confirmed planets in the NASA Exoplanet Archive's confirmed-planet composite table (pscomppars).")
    ]

    public static func source(_ id: SourceID) -> SourceDescriptor {
        sources.first { $0.id == id } ?? sources[0]
    }

    // MARK: Presentation helpers

    public static func planet(named name: String) -> PlanetInfo? {
        Astronomy.planetCatalog.first { $0.name == name }
    }

    public static func planetItem(_ position: PlanetPosition) -> IntelItem? {
        guard let planet = planet(named: position.name) else { return nil }
        return IntelItem(
            id: "planet:\(planet.name)",
            title: planet.name,
            summary: planet.fact,
            source: "NASA JPL · Approximate planetary ephemeris",
            sourceURL: "https://ssd.jpl.nasa.gov/planets/approx_pos.html",
            url: "https://ssd.jpl.nasa.gov/planets/approx_pos.html",
            published: Date(),
            domain: .general,
            epistemic: .confirmed,
            tags: ["planet", "ephemeris", "J2000"],
            metrics: [
                Metric(label: "Distance from Sun", value: String(format: "%.3f AU", position.distanceAU)),
                Metric(label: "Ecliptic longitude", value: String(format: "%.1f°", position.longitudeDeg)),
                Metric(label: "Diameter", value: "\(SpaceFormat.grouped(planet.diameterKM, 0)) km"),
                Metric(label: "Moons", value: "\(planet.moons)"),
                Metric(label: "Day length", value: planet.dayLength),
                Metric(label: "Orbital period", value: planet.yearLength),
                Metric(label: "Mean temperature", value: planet.meanTemperature)
            ],
            priority: 30
        )
    }

    public static func sunItem() -> IntelItem {
        IntelItem(
            id: "star:sun",
            title: "Sun",
            summary: "A G2V main-sequence star holding 99.86% of the solar system's mass. Its 5772 K photosphere drives the heliosphere and all measured space weather.",
            source: "NASA · Sun fact sheet",
            sourceURL: "https://science.nasa.gov/sun/",
            url: "https://science.nasa.gov/sun/",
            published: Date(),
            domain: .solar,
            epistemic: .confirmed,
            tags: ["star", "G2V"],
            metrics: [
                Metric(label: "Mass", value: "1.989 × 10³⁰ kg"),
                Metric(label: "Radius", value: "695,700 km"),
                Metric(label: "Photosphere", value: "5,772 K"),
                Metric(label: "Age", value: "4.6 Gyr")
            ],
            priority: 30
        )
    }

    public static func blackHoleItems() -> [IntelItem] {
        blackHoles.map { hole in
            IntelItem(
                id: "bh:\(hole.id)",
                title: hole.name,
                summary: hole.summary,
                source: hole.source,
                sourceURL: hole.sourceURL,
                url: hole.sourceURL,
                // Sort key only: catalogue ages are known to year precision, so the
                // authoritative value is publicationYear and the UI shows just that.
                published: Date(timeIntervalSince1970: TimeInterval(hole.year - 1970) * 31_556_952),
                publicationYear: hole.year,
                domain: .blackHole,
                epistemic: hole.epistemic,
                tags: [hole.kind, hole.method],
                metrics: [
                    Metric(label: "Mass", value: hole.massLabel),
                    Metric(label: "Distance", value: hole.distanceLabel),
                    Metric(label: "Shadow Ø (derived)", value: hole.shadowLabel)
                ]
            )
        }
    }
}
