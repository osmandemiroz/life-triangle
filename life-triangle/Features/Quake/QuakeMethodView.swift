//
//  QuakeMethodView.swift
//  life-triangle
//
//  "How the earthquake simulator works": every step from shaking strength to
//  hazard score, in plain language, with the formulas and the published
//  sources behind them — and an honest list of what it can't know.
//

import SwiftUI

struct QuakeMethodView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SafetyCard {
                    Text(String(localized: "The earthquake simulator is a preparation tool. It shakes a copy of your scanned room, shows what could slide, topple, or fall, ranks what's most likely to hurt someone, and tells you how to fix it — before an earthquake. It never changes what to do during one: Drop, Cover, and Hold On."))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                MethodSection(title: String(localized: "1. Where the shaking comes from"), systemImage: "waveform.path.ecg") {
                    MethodText(String(localized: "You choose a shaking intensity (the Modified Mercalli scale people experience) or a magnitude and distance. Intensity is converted to peak ground acceleration and velocity with Worden et al. (2012), the relation USGS ShakeMap uses. Magnitude and distance are converted with Joyner & Boore (1981)."))
                    IntensityTable()
                    MethodText(String(localized: "Each simulated earthquake is a synthetic ground-motion record: random waves filtered to the frequencies real ground carries (a Clough–Penzien filter), shaped to build up, peak, and fade, corrected so the ground ends where it started, and tuned to match both the peak acceleration and the peak velocity for that intensity. Records are generated from a fixed seed, so the same room and settings always give the same result."))
                }

                MethodSection(title: String(localized: "2. How your floor shakes"), systemImage: "building.2") {
                    MethodText(String(localized: "Buildings sway, so upper floors shake harder than the ground. The simulator uses ASCE 7-22 §13.3.1: amplification = 1 + a₁·(z/h) + a₂·(z/h)¹⁰, with a₁ and a₂ set by the building's natural period (estimated from its height and what it's made of), z the height of your floor, and h the building's height. The floor's motion is the ground motion plus the building's own sway, scaled to that amplification."))
                    MethodText(String(localized: "Objects standing on unanchored furniture are shaken 20–40 % harder again, because the furniture sways under them."))
                }

                MethodSection(title: String(localized: "3. How weight and balance are estimated"), systemImage: "scalemass") {
                    MethodText(String(localized: "The scan measures each object's size to within a few centimetres. Its type (bookcase, wardrobe, chest of drawers…) is inferred from what RoomPlan recognized and its shape, and turns size into weight using typical densities including contents — a loaded bookcase weighs far more than an empty one. Every weight is shown with its range, and you can correct an object's type."))
                    MethodText(String(localized: "Friction comes from engineering tables for each kind of base (wood, rubber feet, felt, castors) on your floor surface. Whether something is anchored comes only from you — it's never guessed."))
                }

                MethodSection(title: String(localized: "4. How the simulator decides what falls"), systemImage: "cube.transparent") {
                    MethodText(String(localized: "Each object is treated as a rigid block. It slides when the floor's acceleration beats friction (Newmark, 1965), and rocks when it beats g × b ÷ h, where b is half its depth and h the height of its centre of weight. Rocking follows Housner's exact equation (1963), losing energy at every bump. It only topples if it rocks past its tipping angle while still moving outward — a brief jolt rarely does that, which is why the simulator doesn't flag everything taller than it is deep."))
                    MethodText(String(localized: "Walls are solid. An object slides up to a wall and no further, and a wall it would hit before its tipping point stops it overturning that way, so it can only fall into the room. One that does go over comes to rest against the wall, or on the furniture it lands on. Objects on furniture fall if they slide past the edge, or if the furniture under them falls. Wall-hung objects fall if the shaking pulls harder than their fixings hold, and come away from the wall."))
                    MethodText(String(localized: "The whole room is shaken at once, so furniture can't pass through furniture: pieces that slide into each other collide, the lighter one giving way more, and whatever is in the way of something tipping is shoved aside. Only walls and built-in or anchored things can stop something overturning — a nightstand won't hold back a wardrobe — so nearby furniture never makes a result look safer than it is."))
                    MethodText(String(localized: "One simulated earthquake isn't a meaningful answer — whether a block overturns is famously sensitive to the exact motion. So each run is \(QuakeEngine.realisations) earthquakes at the same strength, with every object's friction, weight, and balance varied within their uncertainty. The results say how many of them made each object fail."))
                }

                MethodSection(title: String(localized: "5. How hazards are scored"), systemImage: "list.number") {
                    MethodText(String(localized: "Following FEMA E-74's approach, a score combines how likely an object is to fail with how bad it would be if it did:"))
                    Text(String(localized: "Score = 100 × √likelihood × consequence"))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                    MethodText(String(localized: "Likelihood is the share of simulated earthquakes in which it toppled, fell, or came off the wall (sliding far counts at 30 %). Anchoring cuts likelihood by 95 %. Consequence adds up six published factors:"))
                    ForEach(ConsequenceFactor.Kind.allCases, id: \.self) { kind in
                        LabeledContent(kind.title, value: String(localized: "\(Int(kind.weight * 100)) %"))
                            .font(.subheadline)
                    }
                    MethodText(String(localized: "Impact energy is the weight times the height its centre falls: 10 J scores nothing, 100 J half, 1,000 J full. Bedrooms count 10 % more and children's rooms 25 % more. A few hazards have a minimum score whatever the simulation says: anything above a bed (Severe), an unstrapped water heater (High), and tall unanchored furniture in a child's room (High)."))
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(HazardBand.allCases, id: \.self) { band in
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                HazardBadge(band: band)
                                    .frame(width: 110, alignment: .leading)
                                Text(band.actionText)
                                    .font(.caption)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    MethodText(String(localized: "Bands: Low below 20, Moderate 20–44, High 45–69, Severe 70 and above. The band is what matters; the number's precision isn't real."))
                }

                MethodSection(title: String(localized: "6. What the 3D view shows"), systemImage: "play.rectangle") {
                    MethodText(String(localized: "The 3D view replays one of the simulated earthquakes — the one whose outcome best matches the overall result — so what you watch is the same physics you're told about, not a separate animation. The whole room moves with the floor's real simulated displacement. With Reduce Motion turned on, the room stays still and only the objects move."))
                }

                MethodSection(title: String(localized: "7. What it can't know"), systemImage: "questionmark.circle") {
                    MethodText(String(localized: "Weights are estimated within about ±30 % and friction within ±25 %. Scans are typically accurate to 1–3 cm but can be off by more. Real furniture flexes, doors swing open, and contents shift in ways a rigid block doesn't. A bigger earthquake can occasionally leave standing something a smaller one knocks over. So a Low result is not a guarantee."))
                    MethodText(String(localized: "The simulator looks only at the room's contents. It cannot assess the building's structure or predict whether it will be damaged."))
                }

                MethodSection(title: String(localized: "Sources"), systemImage: "books.vertical") {
                    ForEach(Self.sources, id: \.self) { source in
                        Text(source)
                            .font(.caption)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .screenContent()
        }
        .background(Color.screenBackground)
        .screenTitle(String(localized: "How the Simulator Works"), subtitle: String(localized: "The physics, in plain words"))
    }

    static let sources: [String] = [
        "Worden, C. B., Gerstenberger, M. C., Rhoades, D. A., & Wald, D. J. (2012). Probabilistic relationships between ground-motion parameters and Modified Mercalli intensity in California. Bulletin of the Seismological Society of America, 102(1), 204–221.",
        "Joyner, W. B., & Boore, D. M. (1981). Peak horizontal acceleration and velocity from strong-motion records including records from the 1979 Imperial Valley, California, earthquake. BSSA, 71(6), 2011–2038.",
        "Clough, R. W., & Penzien, J. (1975). Dynamics of Structures. McGraw-Hill. · Der Kiureghian, A., & Neuenhofer, A. (1992). Response spectrum method for multi-support seismic excitations. Earthquake Engineering & Structural Dynamics, 21(8).",
        "Housner, G. W. (1963). The behavior of inverted pendulum structures during earthquakes. BSSA, 53(2), 403–417.",
        "Newmark, N. M. (1965). Effects of earthquakes on dams and embankments. Géotechnique, 15(2), 139–160.",
        "Shenton, H. W. (1996). Criteria for initiation of slide, rock, and slide-rock rigid-body modes. Journal of Engineering Mechanics, 122(7).",
        "ASCE/SEI 7-22. Minimum Design Loads and Associated Criteria for Buildings and Other Structures, §12.8.2.1 and §13.3.1.",
        "FEMA E-74 (2012). Reducing the Risks of Nonstructural Earthquake Damage — A Practical Guide.",
        "FEMA P-530 (2020). Earthquake Safety at Home.",
        "AFAD — Deprem öncesinde yapılması gerekenler (securing furniture and appliances).",
    ]
}

private struct MethodSection<Content: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder var content: Content

    var body: some View {
        SafetyCard(title: title, systemImage: systemImage) {
            VStack(alignment: .leading, spacing: 10) {
                content
            }
        }
    }
}

private struct MethodText: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct IntensityTable: View {
    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                Text(String(localized: "Intensity"))
                Text(String(localized: "Ground acceleration"))
                Text(String(localized: "Velocity"))
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            ForEach(ShakingIntensity.allCases) { intensity in
                GridRow {
                    Text(verbatim: "\(intensity.romanNumeral) · \(intensity.title)")
                    Text(QuakeFormat.acceleration(intensity.groundPGAInG))
                    Text(String(localized: "\(Int(intensity.groundPGVInCmPerS.rounded())) cm/s"))
                }
                .font(.caption.monospacedDigit())
            }
        }
    }
}
