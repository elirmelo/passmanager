//
//  SplashView.swift
//  passmanager
//
//  Created by Elir da Silva Melo on 9/7/25.
//

import SwiftUI

struct SplashView: View {
    @Binding var isDone: Bool
    @State private var fadeIn: Bool = false
    @State private var scaleUp: Bool = false

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 12) {
                Image(systemName: "lock.circle.fill")
                    .font(.system(size: 72, weight: .semibold))
                    .scaleEffect(scaleUp ? 1.0 : 0.85)
                    .opacity(fadeIn ? 1 : 0)

                Text("PassManager")
                    .font(.title2.bold())
                    .opacity(fadeIn ? 1 : 0)

                Text("Oyster Enterprises")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .opacity(fadeIn ? 1 : 0)
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.4)) {
                fadeIn = true
                scaleUp = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    isDone = true
                }
            }
        }
    }
}
