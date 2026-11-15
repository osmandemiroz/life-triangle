//
//  QuakeReportExport.swift
//  life-triangle
//
//  A shareable PDF of an earthquake simulation: the verdict, every hazard
//  ranked with its first fix, the assumptions, and the caveats. Rendered on
//  the device when the user taps Share; nothing is uploaded.
//

import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

nonisolated struct QuakeReportDocument: Transferable {
    let report: QuakeReport

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { document in
            SentTransferredFile(try await document.renderPDF())
        }
    }

    private func renderPDF() async throws -> URL {
        try await MainActor.run { try QuakeReportRenderer.renderPDF(report) }
    }
}

@MainActor
enum QuakeReportRenderer {
    static let pageWidth: CGFloat = 612

    static func renderPDF(_ report: QuakeReport) throws -> URL {
        let safeName = report.roomName.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }.joined(separator: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Earthquake-test-\(safeName.isEmpty ? "room" : safeName).pdf")
        let renderer = ImageRenderer(content: QuakeReportPage(report: report).frame(width: pageWidth).environment(\.colorScheme, .light))
        var renderError: Error?
        renderer.render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let context = CGContext(url as CFURL, mediaBox: &box, nil) else {
                renderError = CocoaError(.fileWriteUnknown)
                return
            }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
        }
        if let renderError { throw renderError }
        return url
    }
}

private struct QuakeReportPage: View {
    let report: QuakeReport

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Earthquake test"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Text(report.roomName)
                    .font(.largeTitle.bold())
                Text(Date.now.formatted(date: .long, time: .shortened))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                detail(String(localized: "Shaking"), report.scenario.title)
                detail(String(localized: "Building"), "\(report.building.floorDescription) · \(report.building.structure.displayName)")
                detail(String(localized: "Room"), "\(report.building.roomUse.displayName) · \(report.building.floorFinish.displayName)")
                detail(String(localized: "Ground"), QuakeFormat.acceleration(report.groundPGAInG))
                detail(String(localized: "Your floor"), "\(QuakeFormat.acceleration(report.floorPGAInG)) (\(QuakeFormat.factor(report.floorAmplification)))")
                detail(String(localized: "Simulated"), String(localized: "\(report.realisations) earthquakes"))
            }

            QuakeVerdictCard(report: report)

            VStack(alignment: .leading, spacing: 10) {
                Text(String(localized: "Everything in the room, worst first"))
                    .font(.headline)
                ForEach(report.simulated) { hazard in
                    HStack(alignment: .top, spacing: 10) {
                        HazardBadge(band: hazard.assessment.band, score: hazard.assessment.score)
                            .frame(width: 120, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(hazard.name).font(.subheadline.weight(.semibold))
                            Text(hazard.assessment.verdict.headline).font(.caption)
                            if let fix = hazard.fixes.first(where: { !hazard.body.appliedFixes.contains($0) }), hazard.assessment.band.isHazard {
                                Text(String(localized: "Fix: \(fix.title)"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    Divider()
                }
            }

            Text(String(localized: "Scores combine how often each object failed across the simulated earthquakes with how bad a failure would be (impact energy, who is in reach, exits, height, glass, gas or water). Weights are estimated within about ±30 % and friction within ±25 %. A Low result is not a guarantee. This is not a structural assessment of the building. During shaking: Drop, Cover, and Hold On."))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(String(localized: "Made with SafeZone AR, on this iPhone. Nothing was uploaded."))
                .font(.caption2)
                .foregroundStyle(.tertiary)
            // Whoever receives the report — family, a landlord — can check their own room.
            Text(String(localized: "Check your own room for free: \(AppLinks.appStore.absoluteString)"))
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(40)
        .background(.white)
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 110, alignment: .leading)
            Text(value)
                .font(.subheadline)
        }
    }
}
