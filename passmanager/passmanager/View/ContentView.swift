//
//  ContentView.swift
//  passmanager
//
//  Root router view: switches between CreateVaultView, UnlockView, and VaultHomeView
//

import SwiftUI

struct ContentView: View {
    @StateObject private var container = AppContainer.shared
    @State private var splashDone = false

    var body: some View {
        ZStack {
            if case .locked = container.session {
                Group {
                    if !VaultConfig.isInitialized {
                        CreateVaultView()
                            .environmentObject(container)
                    } else {
                        UnlockView()
                            .environmentObject(container)
                    }
                }
            } else {
                VaultHomeView()
                    .environmentObject(container)
            }

            if !splashDone {
                SplashView(isDone: $splashDone)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
    }
}
