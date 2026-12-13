import SwiftUI
import PhotosUI

/// 个人详情: avatar, username & ID (read only), phone with MY / SG code, email, reset password, Save.
struct ProfileView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var avatar: Data?
    @State private var country: PhoneCountry = .malaysia
    @State private var phone = ""
    @State private var email = ""
    @State private var photo: PhotosPickerItem?
    @State private var isPickingPhoto = false
    @State private var isChoosingAvatar = false
    @State private var isTakingPhoto = false
    @State private var isResettingPassword = false
    @State private var loaded = false
    @State private var saved = false
    @State private var isConfirmingDelete = false
    @State private var isDeleting = false
    @State private var deleteError: LocalizedStringKey?

    private var original: AppUser? { store.currentUser }

    private var hasChanges: Bool {
        guard let user = original else { return false }
        return avatar != user.avatarData || country != user.phoneCountry
            || phone != user.localPhone || email != user.email
    }

    private var isValid: Bool {
        phone.filter(\.isNumber).count >= 7
            && (email.isEmpty || (email.contains("@") && email.contains(".")))
    }

    var body: some View {
        if let user = original {
            content(user)
        } else {
            SignInPrompt()
        }
    }

    private func content(_ user: AppUser) -> some View {
        List {
            Section {
                Button { isChoosingAvatar = true } label: {
                    VStack(spacing: 10) {
                        avatarImage(user)
                            .overlay(alignment: .bottomTrailing) {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color(.systemBackground))
                                    .frame(width: 32, height: 32)
                                    .background(Color.primary, in: Circle())
                                    .overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 3))
                            }
                        Text("Change Photo").font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(PressableStyle())
                .foregroundStyle(.primary)
                .listRowBackground(Color.clear)
            }

            Section("Account") {
                LabeledContent("Username") { Text(verbatim: user.username) }
                LabeledContent("ID") {
                    Text(verbatim: user.memberID).monospaced().textSelection(.enabled)
                }
            }
            .premiumRows()

            Section {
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
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color(.systemBackground), in: Capsule())
                    }
                    TextField("Phone Number", text: $phone)
                        .keyboardType(.phonePad)
                        .textContentType(.telephoneNumber)
                }
                if store.isLive {
                    // The login email lives in Supabase Auth; changing only the profile copy would break sign-in.
                    HStack {
                        Text("Email")
                        Spacer()
                        Text(verbatim: email).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                } else {
                    TextField("Email", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            } header: {
                Text("Contact")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("We contact you about orders on WhatsApp at this number. Malaysia and Singapore numbers are supported.")
                    if store.isLive {
                        Text("Your email is used to sign in and can't be changed here. Contact us if you need to change it.")
                    }
                }
            }
            .premiumRows()

            Section {
                Button { isResettingPassword = true } label: {
                    Label("Reset Password", systemImage: "key")
                }
                .foregroundStyle(.primary)
            }
            .premiumRows()

            if user.role != .admin {
                Section {
                    Button(role: .destructive) { isConfirmingDelete = true } label: {
                        HStack {
                            Label("Delete Account", systemImage: "trash")
                            Spacer()
                            if isDeleting { ProgressView() }
                        }
                    }
                    .disabled(isDeleting)
                } footer: {
                    Text("Your account and personal data are deleted permanently. Your wallet must be empty and all orders finished first. Completed orders are kept as business records as required by law.")
                }
                .premiumRows()
            }
        }
        .premiumList()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .bottomBar {
            Button(saved ? "Saved" : "Save") { save() }
                .buttonStyle(.capsulePrimary)
                .disabled(!hasChanges || !isValid)
                .sensoryFeedback(.success, trigger: saved)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            avatar = user.avatarData
            country = user.phoneCountry
            phone = user.localPhone
            email = user.email
        }
        .confirmationDialog("Profile Photo", isPresented: $isChoosingAvatar, titleVisibility: .visible) {
            if UIImagePickerController.isSourceTypeAvailable(.camera) {
                Button("Take Photo") { isTakingPhoto = true }
            }
            Button("Choose from Album") { isPickingPhoto = true }
            if avatar != nil {
                Button("Remove Photo", role: .destructive) { withAnimation { avatar = nil } }
            }
            Button("Cancel", role: .cancel) {}
        }
        .photosPicker(isPresented: $isPickingPhoto, selection: $photo, matching: .images)
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    let resized = image.resized(maxSide: 600)
                    withAnimation { avatar = resized.jpegData(compressionQuality: 0.85) }
                }
                photo = nil
            }
        }
        .fullScreenCover(isPresented: $isTakingPhoto) {
            CameraPicker { image in
                let resized = image.resized(maxSide: 600)
                avatar = resized.jpegData(compressionQuality: 0.85)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $isResettingPassword) { ResetPasswordView() }
        .alert("Delete your account?", isPresented: $isConfirmingDelete) {
            Button("Cancel", role: .cancel) {}
            Button("Delete", role: .destructive) { deleteAccount() }
        } message: {
            Text("This cannot be undone.")
        }
        .alert(Text("Cannot Delete Account"), isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            if let deleteError { Text(deleteError) }
        }
    }

    @ViewBuilder
    private func avatarImage(_ user: AppUser) -> some View {
        if let avatar, let image = UIImage(data: avatar) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 96, height: 96)
                .clipShape(Circle())
        } else {
            AvatarView(name: user.name, size: 96)
        }
    }

    private func deleteAccount() {
        isDeleting = true
        Task {
            do {
                try await store.deleteAccount()
                dismiss()
            } catch let error as AppStore.DeleteAccountError {
                deleteError = switch error {
                case .adminAccount: "Admin accounts cannot be deleted."
                case .hasBalance: "Please refund your wallet balance first. Frozen deposits must also be released."
                case .pendingRequests: "Please wait until your wallet requests are processed."
                case .openOrders: "Please wait until all your orders are completed or rejected."
                case .pendingCommissions: "Please wait until your pending commissions are paid."
                case .failed: "Something went wrong. Please try again."
                }
            } catch {
                deleteError = "Something went wrong. Please try again."
            }
            isDeleting = false
        }
    }

    private func save() {
        store.updateProfile(avatar: avatar, phoneCountry: country,
                            phone: phone.trimmingCharacters(in: .whitespaces),
                            email: email.trimmingCharacters(in: .whitespaces))
        saved = true
        Task {
            try? await Task.sleep(for: .milliseconds(600))
            dismiss()
        }
    }
}

/// Current password, new password and confirmation.
struct ResetPasswordView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var current = ""
    @State private var new = ""
    @State private var confirm = ""
    @State private var error: LocalizedStringKey?

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                CapsuleField(title: "Current Password", text: $current, symbol: "lock", isSecure: true)
                CapsuleField(title: "New Password", text: $new, symbol: "key", isSecure: true)
                CapsuleField(title: "Confirm New Password", text: $confirm, symbol: "key.fill", isSecure: true)
                if let error {
                    Text(error).font(.footnote).foregroundStyle(.red)
                } else {
                    Text("At least 6 characters.").font(.footnote).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Reset Password", action: reset)
                    .buttonStyle(.capsulePrimary)
                    .disabled(current.isEmpty || new.isEmpty || confirm.isEmpty)
            }
            .padding(20)
            .screenBackground()
            .navigationTitle("Reset Password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel(Text("Cancel"))
                }
            }
        }
        .presentationDetents([.medium])
        .presentationCornerRadius(32)
    }

    private func reset() {
        Task {
            do {
                try await store.changePassword(current: current, new: new, confirm: confirm)
                dismiss()
            } catch AppStore.PasswordError.wrongCurrent {
                error = "Current password is incorrect."
            } catch AppStore.PasswordError.tooShort {
                error = "New password must be at least 6 characters."
            } catch AppStore.PasswordError.mismatch {
                self.error = "Passwords do not match."
            } catch {
                self.error = "Something went wrong. Please try again."
            }
        }
    }
}
