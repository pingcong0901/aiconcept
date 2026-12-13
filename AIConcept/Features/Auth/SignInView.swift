import SwiftUI

/// 登录: email, password, Sign In; "Forgot password?" on the right; "New user? Create account".
struct SignInView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// Shown as the app's first page (no close button) instead of a sheet.
    var isRoot = false

    @State private var email = ""
    @State private var password = ""
    @State private var failed = false
    @State private var isRegistering = false
    @State private var isResetting = false
    @State private var isWorking = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 28) {
                    header

                    VStack(spacing: 12) {
                        CapsuleField(title: "Email Address", text: $email, symbol: "envelope")
                            .keyboardType(.emailAddress)
                            .textContentType(.username)
                        CapsuleField(title: "Password", text: $password, symbol: "lock", isSecure: true)
                            .textContentType(.password)
                            .onSubmit(signIn)
                        if failed {
                            Text("Incorrect email or password.")
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .transition(.opacity)
                        }
                    }

                    VStack(spacing: 14) {
                        Button(action: signIn) {
                            if isWorking { ProgressView() } else { Text("Sign In") }
                        }
                            .buttonStyle(.capsulePrimary)
                            .disabled(email.isEmpty || password.isEmpty || isWorking)

                        HStack {
                            Spacer()
                            Button("Forgot Password?") { isResetting = true }
                                .font(.subheadline.weight(.semibold))
                                .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 6)
                    }

                    Button {
                        isRegistering = true
                    } label: {
                        HStack(spacing: 4) {
                            Text("New user?").foregroundStyle(.secondary)
                            Text("Create Account").fontWeight(.semibold)
                        }
                        .font(.subheadline)
                    }
                    .buttonStyle(.plain)

                    if !store.isLive { demoAccounts }
                }
                .padding(24)
            }
            .scrollDismissesKeyboard(.interactively)
            .screenBackground()
            .toolbar {
                if !isRoot {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                            .accessibilityLabel(Text("Close"))
                    }
                }
            }
            .sensoryFeedback(.error, trigger: failed) { _, new in new }
            .navigationDestination(isPresented: $isRegistering) {
                RegisterView { dismiss() }
            }
            .sheet(isPresented: $isResetting) {
                ForgotPasswordView(email: email)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 16) {
            Image("BrandIcon")
                .resizable()
                .scaledToFill()
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 84 * 0.2237, style: .continuous))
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

    /// Test accounts for TestFlight; remove before release.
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
                        email = role.rawValue
                        password = role.rawValue
                        signIn()
                    }
                }
            }
        }
        .padding(.top, 12)
    }

    private func signIn() {
        guard !isWorking else { return }
        isWorking = true
        Task {
            let ok = await store.signIn(email: email, password: password)
            isWorking = false
            if ok {
                failed = false
                dismiss()
            } else {
                withAnimation { failed = true }
            }
        }
    }
}

/// 注册: every field is required.
struct RegisterView: View {
    @Environment(AppStore.self) private var store
    var onDone: () -> Void

    @State private var username = ""
    @State private var country: PhoneCountry = .malaysia
    @State private var phone = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirm = ""
    @State private var inviteCode = ""
    @State private var error: LocalizedStringKey?
    @State private var ticked: Set<String> = []
    @State private var isAgentCode = false
    @State private var isWorking = false

    /// Agent invite codes also need the agent rules.
    private var consentGroups: [ConsentGroup] {
        ConsentGroup.account(for: isAgentCode ? .agent : .customer)
    }

    private var isComplete: Bool {
        ![username, phone, email, password, confirm, inviteCode].contains { $0.trimmingCharacters(in: .whitespaces).isEmpty }
            && consentGroups.allSatisfy { ticked.contains($0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                CapsuleField(title: "Username", text: $username, symbol: "at")
                    .textContentType(.username)
                Text("Letters, numbers and _ only.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)

                phoneField

                CapsuleField(title: "Email Address", text: $email, symbol: "envelope")
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                CapsuleField(title: "Create Password", text: $password, symbol: "lock", isSecure: true)
                    .textContentType(.newPassword)
                CapsuleField(title: "Confirm Password", text: $confirm, symbol: "lock.fill", isSecure: true)
                    .textContentType(.newPassword)
                CapsuleField(title: "Invite Code", text: $inviteCode, symbol: "ticket")
                    .textInputAutocapitalization(.characters)

                VStack(spacing: 14) {
                    ForEach(consentGroups) { group in
                        ConsentCheckbox(group: group, isOn: Binding(
                            get: { ticked.contains(group.id) },
                            set: { if $0 { ticked.insert(group.id) } else { ticked.remove(group.id) } }))
                    }
                }
                .padding(.horizontal, 8)
                .padding(.top, 8)

                if let error {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 20)
                }

                Button(action: register) {
                    if isWorking { ProgressView() } else { Text("Register") }
                }
                    .buttonStyle(.capsulePrimary)
                    .padding(.top, 12)
                    .disabled(!isComplete || isWorking)
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
        .screenBackground()
        .navigationTitle("Create Account")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: username) { _, value in
            // English letters, numbers and underscore only.
            let filtered = String(value.filter { ($0.isASCII && ($0.isLetter || $0.isNumber)) || $0 == "_" }.prefix(20))
            if filtered != value { username = filtered }
        }
        .task(id: inviteCode) {
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            let isAgent = await store.checkAgentInviteCode(inviteCode)
            if isAgent != isAgentCode { withAnimation { isAgentCode = isAgent } }
        }
        .onChange(of: phone) { _, value in
            let filtered = String(value.filter { $0.isNumber || $0 == " " || $0 == "-" }.prefix(14))
            if filtered != value { phone = filtered }
        }
    }

    private var phoneField: some View {
        HStack(spacing: 12) {
            Menu {
                Picker("Country Code", selection: $country) {
                    ForEach(PhoneCountry.allCases) { option in
                        Text(verbatim: "\(option.flag) \(option.dialCode)").tag(option)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(verbatim: "\(country.flag) \(country.dialCode)").monospacedDigit()
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                }
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
            }
            Divider().frame(height: 22)
            TextField("Phone Number", text: $phone)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(.secondarySystemBackground), in: Capsule())
    }

    private func register() {
        guard !isWorking else { return }
        isWorking = true
        Task {
            await performRegister()
            isWorking = false
        }
    }

    private func performRegister() async {
        do {
            try await store.register(username: username, country: country, phone: phone, email: email,
                                     password: password, confirm: confirm, inviteCode: inviteCode)
            onDone()
        } catch let failure as AppStore.RegisterError {
            withAnimation {
                error = switch failure {
                case .invalidUsername: "Username needs at least 3 letters, numbers or _."
                case .usernameTaken: "This username is already taken."
                case .invalidPhone: "Please enter a valid phone number."
                case .invalidEmail: "Please enter a valid email address."
                case .emailTaken: "This email is already registered."
                case .passwordTooShort: "Password must be at least 6 characters."
                case .passwordMismatch: "Passwords do not match."
                case .invalidInviteCode: "Invite code not found. Please check with your agent."
                case .failed: "Something went wrong. Please try again."
                }
            }
        } catch {}
    }
}

/// 忘记密码: email → reset link.
struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppStore.self) private var store
    @State var email: String
    @State private var sent = false

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Text("Forgot Password").font(.title3.weight(.bold))
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }
                    .buttonStyle(.circle(size: 34))
                    .accessibilityLabel(Text("Close"))
            }
            if sent {
                Image(systemName: "envelope.badge")
                    .font(.system(size: 30, weight: .semibold))
                    .frame(width: 72, height: 72)
                    .background(Color(.secondarySystemBackground), in: Circle())
                Text("If this email is registered, we've sent a link to reset your password.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Spacer(minLength: 0)
                Button("Done") { dismiss() }
                    .buttonStyle(.capsule(.accent))
            } else {
                Text("Enter the email address of your account and we'll send you a reset link.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                CapsuleField(title: "Email Address", text: $email, symbol: "envelope")
                    .keyboardType(.emailAddress)
                Spacer(minLength: 0)
                Button("Send Reset Link") {
                    let address = email.trimmingCharacters(in: .whitespaces).lowercased()
                    if store.isLive { Task { try? await store.api.sendPasswordReset(email: address) } }
                    withAnimation { sent = true }
                }
                    .buttonStyle(.capsulePrimary)
                    .disabled(!AppStore.isValidEmail(email.trimmingCharacters(in: .whitespaces)))
            }
        }
        .padding(22)
        .presentationDetents([.height(360)])
        .presentationCornerRadius(32)
    }
}
