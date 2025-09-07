# PassManager

## Descrição
O **PassManager** é um aplicativo de gerenciamento de senhas que utiliza criptografia moderna para proteger as informações do usuário.  
Foi desenvolvido em Swift (SwiftUI) com integração de biometria (Face ID / Touch ID) e armazenamento seguro no Keychain.

---

## Funcionalidades
- **Criação de Cofre** protegido por senha mestre (Vault Master Key - VMK).
- **Autenticação Biométrica** (Face ID / Touch ID) para desbloqueio rápido.
- **Armazenamento Seguro** dos registros no banco local, usando criptografia autenticada (AES-GCM).
- **Organização** por título, usuário, senha, notas e tags.
- **Gerador de Senhas Fortes** com indicador de força.
- **Splash Screen** inicial personalizada.

---

## Criptografia
- **Derivação de Chave (KDF):**  
  Atualmente: SHA-256(passphrase || salt).  
  Planejado: substituição por **Argon2id** ou **PBKDF2** para maior robustez.

- **Cifra Simétrica:**  
  AES-GCM (Galois/Counter Mode) através da biblioteca CryptoKit.  
  - Chave: 256 bits (32 bytes).  
  - Nonce: 96 bits (12 bytes), aleatório por operação.  
  - Tag: 128 bits (16 bytes).  
  - Associated Data: `record.id` ou outro identificador, para integridade.

- **Estrutura de Armazenamento (`VaultAeadBox`):**  
  Cada registro é salvo como JSON contendo `{ nonce, ct, tag }`.  
  O `ct` (ciphertext) é o payload cifrado (usuário, senha, notas).

- **Proteção Biométrica:**  
  VMK salva no Keychain com flag `.biometryCurrentSet`.  
  Somente disponível após autenticação por Face ID ou Touch ID.

---

## Estrutura do Projeto
- `CryptoEngine.swift` → Implementa AES-GCM e derivação de chaves.  
- `KeychainService.swift` → Armazena a VMK com biometria no Keychain.  
- `VaultHomeView.swift` → Tela principal com lista de registros.  
- `PasswordDetailView` → Detalhes, copiar/mostrar senhas, editar.  
- `CreateVaultView.swift` → Fluxo inicial de criação do cofre.  
- `UnlockView.swift` → Login com senha ou biometria.  
- `SplashView.swift` → Tela inicial animada.  

---

## Requisitos
- iOS 16+  
- Xcode 15+  
- Swift 5.9+  

---

## Roadmap
- [ ] Migrar KDF para **Argon2id**.  
- [ ] Implementar **AEAD com Associated Data consistente** (ex.: id + metadata).  
- [ ] Exportação/Importação segura de cofres.  
- [ ] Sincronização opcional via iCloud Keychain.  

---

## Licença
Projeto interno da **Oyster Enterprises LLC**.  
Não autorizado para distribuição pública sem permissão.
