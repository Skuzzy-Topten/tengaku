//
//  TenGakuApp.swift
//  TenGaku
//
//  Created by Skuzzy Topten on 8/26/26.
//

import SwiftUI

@main
struct TenGakuApp: App {
    init() {
        NotificationManager.shared.configure()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
