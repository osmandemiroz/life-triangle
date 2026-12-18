workspace "SafeZone AR" "On-device room analysis in the thesis prototype" {
    model {
        resident = person "Household member" "Checks a room before an earthquake."
        sz = softwareSystem "SafeZone AR" "Compares cover locations and furniture hazards." {
            app = container "iOS app" "Builds a room model and simulates shaking." "SwiftUI, RoomPlan, ARKit" {
                room = component "Room model" "Converts a scan and user checks into geometry." "Swift"
                safety = component "SafetyAssessmentEngine" "Rejects cover that overlaps a hazard." "Swift"
                quake = component "QuakeEngine" "Simulates furniture motion and scores each fix." "Swift"
                result = component "Results" "Shows the safety map and ranked hazards." "SwiftUI"
            }
            db = container "Room store" "Keeps scans and user checks on the device." "SwiftData" "Database"
        }
        resident -> sz "Checks hazards and compares fixes"
        resident -> app "Scans a room"
        app -> db "Reads and saves rooms" "SwiftData"
        room -> safety "Supplies geometry"
        room -> quake "Supplies objects"
        safety -> result "Returns zones"
        quake -> result "Returns scores"
    }
    views {
        systemContext sz "Context" {
            include *
            autoLayout lr 220 160
        }
        container sz "Containers" {
            include *
            autoLayout lr 180 140
        }
        component app "Components" {
            include room safety quake result
            autoLayout lr 170 110
        }
        styles {
            element "Element" {
                background #125668
                color #ffffff
                fontSize 26
                width 440
                height 245
            }
            element "Person" {
                shape Person
                background #23364b
            }
            element "Database" {
                shape Cylinder
                background #23364b
            }
            element "Component" {
                width 485
            }
            relationship "Relationship" {
                color #273f55
                fontSize 24
                thickness 4
                style solid
                width 195
            }
        }
    }
}
