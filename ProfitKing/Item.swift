//
//  Item.swift
//  ProfitKing
//
//  Created by RajayGoms on 12/17/26.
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
