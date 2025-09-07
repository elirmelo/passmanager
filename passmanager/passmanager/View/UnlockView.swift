//
//  UnlockView.swift
//  passmanager
//

import SwiftUI

struct UnlockView: View {
    @EnvironmentObject var container: AppContainer
    @State private var passphrase: String = ""
    @State private var showPass: Bool = false
    @State private var error: String?
    @FocusState private var focused: Bool

    private var trimmed: String { passphrase.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var validPass: Bool { trimmed.count >= 8 }

    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 8) {
                Image(systemName: "lock.circle.fill")
                    .font(.system(size: 56, weight: .semibold))
                    .foregroundStyle(.tint)
                Text("Unlock Vault")
                    .font(.title2.bold())
                Text("Digite sua passphrase ou use biometria")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 12)

            // Card
            VStack(spacing: 16) {
                // Passphrase field with toggle + paste
                VStack(alignment: .leading, spacing: 8) {
                    Text("Passphrase").font(.footnote).foregroundStyle(.secondary)
                    HStack(spacing: 10) {
                        Group {
                            if showPass {
                                TextField("••••••••", text: $passphrase)
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                                    .onSubmit { unlockWithPassphrase() }
                            } else {
                                SecureField("••••••••", text: $passphrase)
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                                    .onSubmit { unlockWithPassphrase() }
                            }
                        }
                        .focused($focused)

                        Button {
                            showPass.toggle()
                        } label: {
                            Image(systemName: showPass ? "eye.slash" : "eye")
                                .imageScale(.medium)
                                .accessibilityLabel(showPass ? "Ocultar passphrase" : "Mostrar passphrase")
                        }
                        .buttonStyle(.borderless)

                        Button {
                            if let clip = UIPasteboard.general.string { passphrase = clip }
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .imageScale(.medium)
                                .accessibilityLabel("Colar do clipboard")
                        }
                        .buttonStyle(.borderless)
                    }
                    .textFieldStyle(.roundedBorder)
                }

                if let e = error {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                        Text(e).foregroundStyle(.red)
                        Spacer()
                    }
                    .font(.footnote)
                    .transition(.opacity)
                }

                Button {
                    unlockWithPassphrase()
                } label: {
                    Label("Desbloquear", systemImage: "key.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!validPass)
                .opacity(validPass ? 1 : 0.5)

                Button {
                    unlockWithBiometrics()
                } label: {
                    Label("Face ID / Touch ID", systemImage: "faceid")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
            .padding(20)
            .background(.thinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(radius: 4, y: 2)

            Spacer(minLength: 8)

            Text("Sua passphrase não sai do dispositivo.")
                .font(.footnote)
                .foregroundStyle(.secondary)

#if DEBUG
            Button(role: .destructive) {
                VaultConfig.reset()
                self.error = "Vault reset (DEV). Reabra o app para criar um novo cofre."
            } label: {
                Text("Resetar Cofre (DEV)")
            }
#endif
        }
        .padding(20)
        .onAppear {
            focused = true
            print("[UnlockView] isInitialized=\(VaultConfig.isInitialized) session=\(container.session)")
        }
    }

    private func unlockWithPassphrase() {
        guard validPass else { error = "Passphrase must be at least 8 characters"; return }
        do {
            let salt = container.keychain.deviceSalt()
            let vmk = try container.crypto.deriveVMK(passphrase: trimmed, salt: salt)
            container.setUnlocked(vmk: vmk)
            error = nil
            passphrase = ""
        } catch {
            self.error = "Unlock failed"
        }
    }

    private func unlockWithBiometrics() {
        container.keychain.unlockWithBiometrics { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let vmk):
                    container.setUnlocked(vmk: vmk)
                    self.error = nil
                case .failure:
                    self.error = "Biometric unlock failed"
                }
            }
        }
    }
}
