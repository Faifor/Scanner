//
//  ScannerApp.swift
//  Scanner
//
//  Created by Данила Спиридонов on 19.10.2025.
//

import SwiftUI
import CoreData

@main
struct ScannerApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
