//
//  QuakeDiagnostics.swift
//  life-triangleTests
//
//  Temporary calibration printout (removed before commit).
//

import Foundation
import Testing
@testable import life_triangle

struct QuakeDiagnostics {
    @Test func printDemoRooms() throws {
        var out = ""
        func print(_ line: String) { out += line + "\n" }
        defer { try? out.write(toFile: "/private/tmp/claude-501/-Users-osmandemiroz-development-swiftui-life-triangle/fe7c07a0-fc5d-4b99-9f4f-01ce4f09e52f/scratchpad/diag.txt", atomically: true, encoding: .utf8) }
        for demo in DemoRoom.allCases {
            for intensity in [ShakingIntensity.vi, .vii, .viii, .ix] {
                let start = Date()
                let report = QuakeEngine.simulate(demo.input, scenario: QuakeScenario(source: .intensity(intensity)))
                print("=== \(demo) \(intensity.romanNumeral) ground \(String(format: "%.2f", report.groundPGAInG))g floor \(String(format: "%.2f", report.floorPGAInG))g pgv \(String(format: "%.2f", report.floorPGV)) Hf \(String(format: "%.2f", report.floorAmplification)) dur \(String(format: "%.1f", report.playback.duration)) took \(String(format: "%.2f", Date().timeIntervalSince(start)))s")
                for h in report.hazards {
                    let o = h.outcome
                    let b = h.body
                    print(String(format: "  %-22@ %-9@ score %3d %-9@ L %.2f C %.2f | top %d fall %d mount %d spill %d walk %d rock %d slid %d | m %.0fkg b %.2f h %.2f mu %.2f amp %.1f blk %d/%d | %@", b.archetype.rawValue as NSString, "\(b.placement)".prefix(9).description as NSString, h.assessment.score, h.assessment.band.rawValue as NSString, h.assessment.likelihood, h.assessment.consequence, o.toppled, o.fellOff, o.mountFailed, o.spilled, o.walked, o.rocked, o.slid, b.mass.kg, b.halfWidth, b.comHeight, b.staticFriction, b.supportAmplification, b.blockedPositive ? 1 : 0, b.blockedNegative ? 1 : 0, h.assessment.verdict.headline as NSString))
                }
                print("  events: \(report.playback.events.map(\.message))")
            }
        }
    }
}
