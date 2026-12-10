import SwiftUI

struct SignInView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var username = ""
    @State private var password = ""
    @State private var failed = false
    @State private var isRegistering = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    header

                    VStack(spacing: 12) {
                        CapsuleField(title: "Username", text: $username, symbol: "person")
                            .textContentType(.username)
                        CapsuleField(title: "Password", text: $password, symbol: "lock", isSecure: true)
                            .textContentType(.password)
                            .onSubmit(signIn)
                        if failed {
                            Text("Incorrect username or password.")
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .transition(.opacity)
                        }
                    }

                    Button("Sign In", action: signIn)
                        .buttonStyle(.capsulePrimary)
                        .disabled(username.isEmpty || password.isEmpty)

                    demoAccounts

                    Button {
                        isRegistering = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("New here?").foregroundStyle(.secondary)
                            Text("Create Account").fontWeight(.semibold)
                        }
                        .font(.subheadline)
                    }
                    .buttonStyle(.plain)
                }
                .padding(24)
            }
            .screenBackground()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.circle(size: 32))
                        .accessibilityLabel(Text("Close"))
                }
            }
            .sensoryFeedback(.error, trigger: failed) { _, new in new }
            .navigationDestination(isPresented: $isRegistering) {
                RegisterView { dismiss() }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 16) {
            Image(systemName: "star.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(Color(.systemBackground))
                .frame(width: 76, height: 76)
                .background(Color.primary, in: Circle())
            VStack(spacing: 6) {
                Text("Welcome to \(AppConfig.brandName)")
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text("Malaysia's premium plate marketplace")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 8)
    }

    private var demoAccounts: some View {
        VStack(spacing: 14) {
            HStack {
                Rectangle().frame(height: 0.5).foregroundStyle(.quaternary)
                Text("Demo Accounts").font(.caption).foregroundStyle(.secondary).fixedSize()
                Rectangle().frame(height: 0.5).foregroundStyle(.quaternary)
            }
            HStack(spacing: 8) {
                ForEach(UserRole.allCases) { role in
                    QuickActionButton(title: role.title, symbol: role.symbol) {
                        username = role.rawValue
                        password = role.rawValue
                        signIn()
                    }
                }
            }
        }
    }

    private func signIn() {
        if store.signIn(username: username, password: password) {
            failed = false
            dismiss()
        } else {
            withAnimation { failed = true }
        }
    }
}

struct RegisterView: View {
    @Environment(AppStore.self) private var store
    var onDone: () -> Void

    @State private var name = ""
    @State private var phone = ""
    @State private var username = ""
    @State private var password = ""
    @State private var referrer = ""
    @State private var error: LocalizedStringKey?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                CapsuleField(title: "Full Name", text: $name, symbol: "person")
                CapsuleField(title: "Phone (WhatsApp)", text: $phone, symbol: "phone")
                    .keyboardType(.phonePad)
                CapsuleField(title: "Username", text: $username, symbol: "at")
                CapsuleField(title: "Password", text: $password, symbol: "lock", isSecure: true)
                CapsuleField(title: "Referral Code (Optional)", text: $referrer, symbol: "ticket")

                if let error {
                    Text(error).font(.footnote).foregroundStyle(.red)
                }

                Button("Create Account", action: register)
                    .buttonStyle(.capsulePrimary)
                    .padding(.top, 12)
                    .disabled(name.isEmpty || phone.isEmpty || username.isEmpty || password.isEmpty)
            }
            .padding(24)
        }
        .screenBackground()
        .navigationTitle("Create Account")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func register() {
        do {
            try store.register(name: name, phone: phone, username: username, password: password, referrer: referrer)
            onDone()
        } catch AppStore.RegisterError.usernameTaken {
            error = "This username is already taken."
        } catch {
            self.error = "Username needs 3+ characters and password 4+ characters."
        }
    }
}
