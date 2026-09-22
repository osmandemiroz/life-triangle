//
//  SpatialIntersectionTests.swift
//  life-triangleTests
//

import Testing
@testable import life_triangle

struct SpatialIntersectionTests {

    @Test func overlappingRectanglesIntersect() {
        let a = Fixtures.rect(x: 0, z: 0, w: 2, d: 2)
        let b = Fixtures.rect(x: 0.5, z: 0.5, w: 2, d: 2)
        #expect(SpatialIntersectionEngine.rectanglesIntersect(a, b))
    }

    @Test func farApartRectanglesDoNotIntersect() {
        let a = Fixtures.rect(x: 0, z: 0, w: 1, d: 1)
        let b = Fixtures.rect(x: 10, z: 10, w: 1, d: 1)
        #expect(!SpatialIntersectionEngine.rectanglesIntersect(a, b))
    }

    @Test func distanceBetweenSeparatedRectanglesIsAccurate() {
        let a = Fixtures.rect(x: 0, z: 0, w: 1, d: 1) // spans -0.5...0.5
        let b = Fixtures.rect(x: 3, z: 0, w: 1, d: 1) // spans 2.5...3.5
        let distance = SpatialIntersectionEngine.horizontalDistance(a, b)
        #expect(abs(distance - 2.0) < 0.01)
    }

    @Test func distanceIsZeroWhenOverlapping() {
        let a = Fixtures.rect(x: 0, z: 0, w: 2, d: 2)
        let b = Fixtures.rect(x: 0.2, z: 0.2, w: 2, d: 2)
        #expect(SpatialIntersectionEngine.horizontalDistance(a, b) == 0)
    }

    @Test func rotatedRectanglesIntersectCorrectly() {
        let a = Fixtures.rect(x: 0, z: 0, w: 2, d: 0.2, yaw: 0)
        let b = Fixtures.rect(x: 0, z: 0, w: 2, d: 0.2, yaw: .pi / 2)
        #expect(SpatialIntersectionEngine.rectanglesIntersect(a, b))
    }

    @Test func clearanceCheckRespectsDistance() {
        let a = Fixtures.rect(x: 0, z: 0, w: 1, d: 1)
        let b = Fixtures.rect(x: 2, z: 0, w: 1, d: 1) // 1m gap between edges
        #expect(SpatialIntersectionEngine.isWithinClearance(a, of: b, clearance: 1.5))
        #expect(!SpatialIntersectionEngine.isWithinClearance(a, of: b, clearance: 0.5))
    }

    @Test func expandedRectangleGrowsBySpecifiedMargin() {
        let a = Fixtures.rect(x: 0, z: 0, w: 1, d: 1)
        let expanded = a.expanded(by: 0.5)
        #expect(abs(expanded.halfWidth - 1.0) < 0.001)
        #expect(abs(expanded.halfDepth - 1.0) < 0.001)
    }

    @Test func verticallySeparatedRectanglesDoNotDirectlyIntersect() {
        let floor = Fixtures.rect(x: 0, z: 0, w: 1, d: 1, minY: 0, maxY: 0.5)
        let ceiling = Fixtures.rect(x: 0, z: 0, w: 1, d: 1, minY: 2.0, maxY: 2.5)
        #expect(!SpatialIntersectionEngine.rectanglesIntersect(floor, ceiling))
    }
}
