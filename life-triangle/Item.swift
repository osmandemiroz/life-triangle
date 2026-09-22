//
//  Item.swift
//  life-triangle
//
//  Created by Osman Demiröz on 22.09.2026.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
