//
//  AppLog.swift
//  life-triangle
//
//  Unified logging categories. On-device only — nothing is ever sent
//  anywhere (spec §33).
//

import OSLog

nonisolated enum AppLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "life-triangle"

    static let persistence = Logger(subsystem: subsystem, category: "persistence")
    static let scan = Logger(subsystem: subsystem, category: "scan")
    static let ar = Logger(subsystem: subsystem, category: "ar")
    static let purchases = Logger(subsystem: subsystem, category: "purchases")
    static let emergency = Logger(subsystem: subsystem, category: "emergency")
}
