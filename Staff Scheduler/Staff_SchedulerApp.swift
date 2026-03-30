//
//  Staff_SchedulerApp.swift
//  Staff Scheduler
//
//  Created by David Elbancol on 3/30/26.
//

import SwiftUI
import CoreData

@main
struct Staff_SchedulerApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
