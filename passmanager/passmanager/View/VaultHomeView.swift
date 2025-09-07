//
//  ContentView.swift
//  passmanager
//
//  Simple wrapper that routes between CreateVaultView, UnlockView and VaultHomeView.
//



import SwiftUI

struct VaultHomeView: View {
    @EnvironmentObject var container: AppContainer
    @State private var items: [VaultItemMeta] = []
    @State private var query: String = ""
    @State private var showingCreate = false

    var body: some View {
        NavigationStack {
            List(items) { meta in
                NavigationLink(value: meta.id) {
                    HStack {
                        Text(meta.title)
                        Spacer()
                        Text(meta.type.rawValue)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .overlay(Group {
                if items.isEmpty { Text("No items yet").foregroundStyle(.secondary) }
            })
            .searchable(text: $query)
            .onSubmit(of: .search) { reload() }
            .navigationTitle("Vault")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: { reload() }) { Image(systemName: "arrow.clockwise") }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        // Close the store, clear local list, and go back to login
                        container.store.close()
                        items.removeAll()
                        container.session = .locked
                    } label: {
                        Label("Sair", systemImage: "lock")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingCreate = true }) { Image(systemName: "plus") }
                }
            }
            .sheet(isPresented: $showingCreate) {
                CreateItemSheet { title, username, secret in
                    // Attempt to save via container convenience if available
                    if let save = (container as AnyObject) as? AppContainer {
                        save.save(title: title, username: username, secret: secret)
                    }
                    reload()
                }
                .environmentObject(container)
            }
            .navigationDestination(for: String.self) { id in
                PasswordDetailView(itemID: id)
                    .environmentObject(container)
            }
            .onAppear { reload() }
        }
    }

    private func reload() {
        do {
            let result = try container.store.listItems(query: query.isEmpty ? nil : query)
            items = result
        } catch {
            print("Reload error:", error)
            items = []
        }
    }
}

private struct CreateItemSheet: View {
    @Environment(\.dismiss) private var dismiss

    // Inputs
    @State private var title = ""
    @State private var username = ""
    @State private var secret = ""
    @State private var notes = ""
    @State private var tags: String = ""

    // UI State
    @FocusState private var focusedField: Field?
    @State private var showPassword: Bool = false
    @State private var generatedThisSession: Bool = false

    let onSave: (String, String, String) -> Void

    enum Field { case title, username, secret, notes, tags }

    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        secret.count >= 8
    }

    // Simple strength heuristic
    private var strength: Double {
        var score = 0
        if secret.count >= 8 { score += 1 }
        if secret.count >= 12 { score += 1 }
        if secret.range(of: "[0-9]", options: .regularExpression) != nil { score += 1 }
        if secret.range(of: "[A-Z]", options: .regularExpression) != nil { score += 1 }
        if secret.range(of: "[a-z]", options: .regularExpression) != nil { score += 1 }
        if secret.range(of: "[^A-Za-z0-9]", options: .regularExpression) != nil { score += 1 }
        return min(1.0, Double(score) / 6.0)
    }

    private var strengthLabel: String {
        switch strength {
        case 0..<0.34: return "Fraca"
        case 0.34..<0.67: return "Média"
        default: return "Forte"
        }
    }

    private var strengthTint: Color {
        switch strength {
        case 0..<0.34: return .red
        case 0.34..<0.67: return .orange
        default: return .green
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Detalhes") {
                    TextField("Título", text: $title)
                        .focused($focusedField, equals: .title)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .username }

                    TextField("Usuário ou e‑mail", text: $username)
                        .textContentType(.username)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .focused($focusedField, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .secret }

                    HStack(spacing: 12) {
                        Group {
                            if showPassword {
                                TextField("Senha", text: $secret)
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                            } else {
                                SecureField("Senha", text: $secret)
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                            }
                        }
                        .focused($focusedField, equals: .secret)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .notes }

                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                        }

                        Button {
                            secret = generatePassword()
                            generatedThisSession = true
                        } label: {
                            Image(systemName: "wand.and.stars")
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: strength)
                            .tint(strengthTint)
                        Text("Força: \(strengthLabel)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }

                Section("Anotações") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                        .focused($focusedField, equals: .notes)
                }

                Section("Tags (separadas por vírgula)") {
                    TextField("ex.: trabalho, e‑commerce", text: $tags)
                        .focused($focusedField, equals: .tags)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }

                if generatedThisSession {
                    Section {
                        Label("Uma senha forte foi gerada automaticamente", systemImage: "checkmark.seal")
                            .foregroundStyle(.green)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("Nova Senha")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        onSave(title, username, secret)
                        dismiss()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear { focusedField = .title }
        }
    }

    private func generatePassword(length: Int = 16) -> String {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let capitals = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let digits = Array("0123456789")
        let symbols = Array("!@#$%^&*()-_=+[]{};:,.?/|")
        let all = letters + capitals + digits + symbols
        var pwd: [Character] = []
        func pick(_ arr: [Character]) { if let c = arr.randomElement() { pwd.append(c) } }
        pick(letters); pick(capitals); pick(digits); pick(symbols)
        while pwd.count < length { if let c = all.randomElement() { pwd.append(c) } }
        return String(pwd.shuffled())
    }
}

private struct PasswordDetailView: View {
    @EnvironmentObject var container: AppContainer
    @Environment(\.dismiss) private var dismiss
    let itemID: String

    @State private var meta: VaultItemMeta?
    @State private var username: String = ""
    @State private var secret: String = ""
    @State private var notes: String = ""
    @State private var tagsString: String = ""
    @State private var showSecret: Bool = false
    @State private var error: String?
    @State private var showingEdit: Bool = false

    var body: some View {
        Form {
            if let error {
                Section {
                    Text(error).foregroundStyle(.red)
                }
            }
            Section("Detalhes") {
                Text(meta?.title ?? "—")
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Usuário")
                        Spacer()
                        Text(username.isEmpty ? "—" : username)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        UIPasteboard.general.string = username
                    } label: {
                        Label("Copiar Usuário", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .font(.subheadline)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Senha")
                        Spacer()
                        Group {
                            if showSecret {
                                Text(secret.isEmpty ? "—" : secret)
                                    .foregroundStyle(.secondary)
                                    .textSelection(.enabled)
                            } else {
                                Text(secret.isEmpty ? "—" : String(repeating: "•", count: max(4, min(12, secret.count))))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    HStack {
                        Button {
                            showSecret.toggle()
                        } label: {
                            Label(showSecret ? "Ocultar" : "Mostrar", systemImage: showSecret ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                        .font(.subheadline)
                        Spacer()
                        Button {
                            UIPasteboard.general.string = secret
                        } label: {
                            Label("Copiar Senha", systemImage: "key.horizontal.fill")
                        }
                        .buttonStyle(.borderless)
                        .font(.subheadline)
                    }
                }
            }
            Section {
                Button {
                    let combo = username + "\t" + secret
                    UIPasteboard.general.string = combo
                } label: {
                    Label("Copiar usuário + senha", systemImage: "square.on.square")
                }
            }
        }
        .navigationTitle(meta?.title ?? "Detalhes")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Voltar") {
                    // Pop the navigation stack
                    // In SwiftUI NavigationStack, this is done via dismiss()
                    dismiss()
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Editar") { showingEdit = true }
            }
        }
        .sheet(isPresented: $showingEdit) {
            if let meta {
                EditItemSheet(itemID: itemID,
                              currentTitle: meta.title,
                              currentUsername: username,
                              currentSecret: secret,
                              currentNotes: notes,
                              currentTags: tagsString) {
                    load()
                }
                .environmentObject(container)
            }
        }
        .onAppear { load() }
    }

    private func load() {
        do {
            let rec = try container.store.fetchItem(id: itemID)
            self.meta = rec.meta
            if let dict = try? JSONDecoder().decode([String:String].self, from: rec.payload) {
                self.username = dict["username"] ?? ""
                self.secret = dict["secret"] ?? ""
                self.notes = dict["notes"] ?? ""
                self.tagsString = rec.meta.tags.joined(separator: ", ")
            } else {
                self.username = ""
                self.secret = ""
                self.notes = ""
                self.tagsString = ""
            }
        } catch {
            self.error = String(describing: error)
        }
    }
}

private struct EditItemSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var container: AppContainer

    let itemID: String
    @State private var title: String
    @State private var username: String
    @State private var secret: String
    @State private var notes: String
    @State private var tags: String

    // UI State
    @FocusState private var focusedField: Field?
    @State private var showPassword: Bool = false
    @State private var generatedThisSession: Bool = false

    var onSaved: () -> Void

    enum Field { case title, username, secret, notes, tags }

    init(itemID: String,
         currentTitle: String,
         currentUsername: String,
         currentSecret: String,
         currentNotes: String,
         currentTags: String,
         onSaved: @escaping () -> Void) {
        self.itemID = itemID
        _title = State(initialValue: currentTitle)
        _username = State(initialValue: currentUsername)
        _secret = State(initialValue: currentSecret)
        _notes = State(initialValue: currentNotes)
        _tags = State(initialValue: currentTags)
        self.onSaved = onSaved
    }

    // Validation
    private var isValid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        secret.count >= 8
    }

    // Strength heuristic
    private var strength: Double {
        var score = 0
        if secret.count >= 8 { score += 1 }
        if secret.count >= 12 { score += 1 }
        if secret.range(of: "[0-9]", options: .regularExpression) != nil { score += 1 }
        if secret.range(of: "[A-Z]", options: .regularExpression) != nil { score += 1 }
        if secret.range(of: "[a-z]", options: .regularExpression) != nil { score += 1 }
        if secret.range(of: "[^A-Za-z0-9]", options: .regularExpression) != nil { score += 1 }
        return min(1.0, Double(score) / 6.0)
    }

    private var strengthLabel: String {
        switch strength {
        case 0..<0.34: return "Fraca"
        case 0.34..<0.67: return "Média"
        default: return "Forte"
        }
    }

    private var strengthTint: Color {
        switch strength {
        case 0..<0.34: return .red
        case 0.34..<0.67: return .orange
        default: return .green
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Detalhes") {
                    TextField("Título", text: $title)
                        .focused($focusedField, equals: .title)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .username }

                    TextField("Usuário ou e‑mail", text: $username)
                        .textContentType(.username)
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                        .focused($focusedField, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .secret }

                    VStack(alignment: .leading, spacing: 10) {
                        Group {
                            if showPassword {
                                TextField("Senha", text: $secret)
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                            } else {
                                SecureField("Senha", text: $secret)
                                    .textContentType(.password)
                                    .textInputAutocapitalization(.never)
                                    .keyboardType(.asciiCapable)
                            }
                        }
                        .focused($focusedField, equals: .secret)
                        .submitLabel(.next)
                        .onSubmit { focusedField = .notes }

                        HStack {
                            Button {
                                showPassword.toggle()
                            } label: {
                                Label(showPassword ? "Ocultar" : "Mostrar", systemImage: showPassword ? "eye.slash" : "eye")
                            }
                            .buttonStyle(.bordered)

                            Spacer()

                            Button {
                                secret = generatePassword()
                                generatedThisSession = true
                            } label: {
                                Label("Gerar Senha", systemImage: "wand.and.stars")
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: strength)
                            .tint(strengthTint)
                        Text("Força: \(strengthLabel)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 4)
                }

                Section("Anotações") {
                    TextEditor(text: $notes)
                        .frame(minHeight: 80)
                        .focused($focusedField, equals: .notes)
                }

                Section("Tags (separadas por vírgula)") {
                    TextField("ex.: trabalho, e‑commerce", text: $tags)
                        .focused($focusedField, equals: .tags)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }

                if generatedThisSession {
                    Section {
                        Label("Uma senha forte foi gerada automaticamente", systemImage: "checkmark.seal")
                            .foregroundStyle(.green)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("Editar Item")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        save()
                        dismiss()
                        onSaved()
                    }
                    .disabled(!isValid)
                }
            }
            .onAppear { focusedField = .title }
        }
    }

    private func save() {
        do {
            // Parse tags: split by comma and trim spaces; ignore empties
            let parsedTags = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            let meta = VaultItemMeta(id: itemID, type: .login, title: title, tags: parsedTags, updatedAt: Date())
            let payloadDict: [String: String] = [
                "username": username,
                "secret": secret,
                "notes": notes
            ]
            let payloadData = try JSONEncoder().encode(payloadDict)
            let record = VaultItemRecord(id: itemID, meta: meta, payload: payloadData)
            try container.store.upsertItem(record)
        } catch {
            print("Erro ao salvar item editado:", error)
        }
    }

    private func generatePassword(length: Int = 16) -> String {
        let letters = Array("abcdefghijklmnopqrstuvwxyz")
        let capitals = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let digits = Array("0123456789")
        let symbols = Array("!@#$%^&*()-_=+[]{};:,.?/|")
        let all = letters + capitals + digits + symbols
        var pwd: [Character] = []
        func pick(_ arr: [Character]) { if let c = arr.randomElement() { pwd.append(c) } }
        pick(letters); pick(capitals); pick(digits); pick(symbols)
        while pwd.count < length { if let c = all.randomElement() { pwd.append(c) } }
        return String(pwd.shuffled())
    }
}

