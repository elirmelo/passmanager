//
//  CreateVaultView.swift
//  passmanager
//
//  Created by Elir da Silva Melo on 9/4/25.
//

import SwiftUI

struct CreateVaultView: View {
    @EnvironmentObject var container: AppContainer
    @State private var name: String = ""
    @State private var email: String = ""
    @State private var pass1: String = ""
    @State private var pass2: String = ""
    @State private var showPass1: Bool = false
    @State private var showPass2: Bool = false
    @State private var enableBiometrics: Bool = true
    @State private var error: String?
    @FocusState private var focused: Field?

    enum Field { case name, email, pass1, pass2 }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text("Create Your Vault").font(.title2.weight(.semibold))
                Text("Register your account locally with a master passphrase.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 12)

            TextField("Name", text: $name)
                .textContentType(.name)
                .autocapitalization(.words)
                .focused($focused, equals: .name)
                .padding()
                .background(RoundedRectangle(cornerRadius: 12).stroke(.tertiary))

            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .autocapitalization(.none)
                .focused($focused, equals: .email)
                .padding()
                .background(RoundedRectangle(cornerRadius: 12).stroke(.tertiary))

            HStack {
                if showPass1 {
                    TextField("New passphrase", text: $pass1)
                        .textContentType(.newPassword)
                        .autocapitalization(.none)
                        .focused($focused, equals: .pass1)
                } else {
                    SecureField("New passphrase", text: $pass1)
                        .textContentType(.newPassword)
                        .focused($focused, equals: .pass1)
                }
                Button { showPass1.toggle() } label: {
                    Image(systemName: showPass1 ? "eye.slash" : "eye")
                }
                .buttonStyle(.plain)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).stroke(.tertiary))

            HStack {
                if showPass2 {
                    TextField("Confirm passphrase", text: $pass2)
                        .textContentType(.newPassword)
                        .autocapitalization(.none)
                        .focused($focused, equals: .pass2)
                } else {
                    SecureField("Confirm passphrase", text: $pass2)
                        .textContentType(.newPassword)
                        .focused($focused, equals: .pass2)
                }
                Button { showPass2.toggle() } label: {
                    Image(systemName: showPass2 ? "eye.slash" : "eye")
                }
                .buttonStyle(.plain)
            }
            .padding()
            .background(RoundedRectangle(cornerRadius: 12).stroke(.tertiary))

            Toggle("Enable Face ID / Touch ID", isOn: $enableBiometrics)
                .tint(.accentColor)
                .padding(.top, 4)

            if let e = error { Text(e).foregroundStyle(.red) }

            Button {
                createVault()
            } label: {
                Text("Create Vault").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .padding(.top, 4)

            Spacer()
        }
        .padding(20)
        .onAppear { focused = .name }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    private func createVault() {
        // Basic validations
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { error = "Name is required"; return }
        guard email.contains("@"), email.contains(".") else { error = "Valid email is required"; return }
        guard pass1.count >= 8 else { error = "Passphrase must be at least 8 characters"; return }
        guard pass1 == pass2 else { error = "Passphrases do not match"; return }
        error = nil

        do {
            // Derive VMK (stubbed with SHA256; replace with Argon2id later)
            let salt = container.keychain.deviceSalt()
            let vmk = try container.crypto.deriveVMK(passphrase: pass1, salt: salt)

            // 1) Store passphrase verifier for future validation
            container.storeVerifier(for: vmk)

            // 2) (Optional) Store VMK in Keychain protected by biometrics so unlockWithBiometrics can retrieve it
            if enableBiometrics {
                do {
                    try container.keychain.storeVMKWithBiometry(vmk)
                } catch {
                    // Não bloqueia a criação do cofre; apenas informa que a biometria não foi configurada
                    self.error = "Não foi possível configurar Face ID/Touch ID agora. Você pode tentar novamente nas configurações."
                }
            }

            // 3) Finally, open session with the derived VMK
            container.setUnlocked(vmk: vmk)

            // 4) Save owner identity as first item (payload ainda sem criptografia AEAD)
            let id = UUID().uuidString
            let meta = VaultItemMeta(
                id: id,
                type: .identity,
                title: "Owner",
                tags: ["profile"],
                updatedAt: Date()
            )
            let secret: [String: String] = [
                "name": name,
                "email": email
            ]
            let plain = (try? JSONSerialization.data(withJSONObject: secret, options: [])) ?? Data()
            let payload = plain // TODO: replace with AEAD encrypt once CryptoService.aeadEncrypt is implemented
            let record = VaultItemRecord(id: id, meta: meta, payload: payload)
            try container.store.upsertItem(record)

            // 5) Mark first-run completed
            VaultConfig.markInitialized()
        } catch {
            self.error = "Failed to create vault"
        }
    }
}
