//
//  FloorPlanTests.swift
//  life-triangleTests
//
//  The floor plan is how most users read their results, so its projection
//  (fit, alignment, and tap hit-testing inverse) must be exact.
//

import CoreGraphics
import Testing
@testable import life_triangle

struct FloorPlanTests {

    private let size = CGSize(width: 300, height: 200)

    @Test func projectionRoundTripsPoints() {
        let footprints = [Fixtures.rect(x: 1, z: -2, w: 4, d: 3, yaw: 0.3)]
        let projection = FloorPlanProjection(footprints: footprints, alignmentYaw: 0.3, size: size, padding: 10)
        for point in [SIMD2<Float>(1, -2), SIMD2(-0.5, 0.7), SIMD2(2.2, -3.1)] {
            let back = projection.planPoint(projection.point(point))
            #expect(abs(back.x - point.x) < 0.001)
            #expect(abs(back.y - point.y) < 0.001)
        }
    }

    @Test func rotatedWallIsDrawnHorizontalOrVertical() {
        let wall = Fixtures.rect(x: 0, z: 0, w: 4, d: 0.12, yaw: 0.42)
        let projection = FloorPlanProjection(footprints: [wall], alignmentYaw: 0.42, size: size, padding: 10)
        let axis = wall.axes.x * wall.halfWidth
        let start = projection.point(SIMD2(wall.centerX, wall.centerZ) - axis)
        let end = projection.point(SIMD2(wall.centerX, wall.centerZ) + axis)
        let isHorizontal = abs(start.y - end.y) < 0.01
        let isVertical = abs(start.x - end.x) < 0.01
        #expect(isHorizontal || isVertical)
    }

    @Test func contentFitsInsidePadding() {
        let footprints = [Fixtures.rect(x: 0, z: 0, w: 5, d: 4)]
        let padding: CGFloat = 12
        let projection = FloorPlanProjection(footprints: footprints, alignmentYaw: 0, size: size, padding: padding)
        for corner in footprints[0].corners {
            let p = projection.point(corner)
            #expect(p.x >= padding - 0.01 && p.x <= size.width - padding + 0.01)
            #expect(p.y >= padding - 0.01 && p.y <= size.height - padding + 0.01)
        }
    }

    @Test func convexHullDropsInteriorPoints() {
        let points = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 0, y: 10), CGPoint(x: 5, y: 5)]
        let hull = ConvexHull.of(points)
        #expect(hull.count == 4)
        #expect(!hull.contains(CGPoint(x: 5, y: 5)))
    }
}
