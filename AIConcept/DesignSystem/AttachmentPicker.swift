import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Square upload box for one photo / document.
struct AttachmentTile: View {
    let slot: DocumentSlot
    let attachment: Attachment?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Color(.secondarySystemBackground)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay { preview }
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        if attachment != nil {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(.systemBackground))
                                .frame(width: 22, height: 22)
                                .background(Color.primary, in: Circle())
                                .padding(6)
                        }
                    }
                Text(slot.title)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(.primary)
    }

    @ViewBuilder
    private var preview: some View {
        if let attachment, !attachment.isPDF, let image = UIImage(data: attachment.data) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else if let attachment {
            VStack(spacing: 6) {
                Image(systemName: "doc.richtext.fill").font(.title2)
                Text(verbatim: attachment.fileName)
                    .font(.caption2)
                    .lineLimit(1)
                    .padding(.horizontal, 8)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: slot.symbol)
                    .font(.system(size: 20, weight: .semibold))
                Image(systemName: "plus")
                    .font(.caption.weight(.bold))
            }
            .foregroundStyle(.secondary)
        }
    }
}

/// One set of pickers (camera / album / files) shared by every tile on a page.
/// Setting `slot` opens the source menu; it is reset at once so the same box can be tapped again.
struct AttachmentPickers: ViewModifier {
    @Binding var slot: DocumentSlot?
    @Binding var attachments: [DocumentSlot: Attachment]

    @State private var target: DocumentSlot?
    @State private var isChoosingSource = false
    @State private var isShowingCamera = false
    @State private var isShowingLibrary = false
    @State private var isShowingFiles = false
    @State private var libraryItem: PhotosPickerItem?

    func body(content: Content) -> some View {
        content
            .onChange(of: slot) { _, new in
                guard let new else { return }
                target = new
                slot = nil
                isChoosingSource = true
            }
            .confirmationDialog("Upload", isPresented: $isChoosingSource, titleVisibility: .hidden) {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Take Photo") { isShowingCamera = true }
                }
                Button("Choose from Album") { isShowingLibrary = true }
                Button("Choose File") { isShowingFiles = true }
                if let target, attachments[target] != nil {
                    Button("Remove", role: .destructive) { attachments[target] = nil }
                }
                Button("Cancel", role: .cancel) {}
            }
            .fullScreenCover(isPresented: $isShowingCamera) {
                CameraPicker { image in
                    if let target, let data = image.jpegData(compressionQuality: 0.7) {
                        attachments[target] = Attachment(slot: target, data: data)
                    }
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: $isShowingLibrary, selection: $libraryItem, matching: .images)
            .onChange(of: libraryItem) { _, item in
                guard let item, let target else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        // Re-encode (HEIC → JPEG) and shrink.
                        let jpeg = UIImage(data: data)?.jpegData(compressionQuality: 0.7) ?? data
                        attachments[target] = Attachment(slot: target, data: jpeg)
                    }
                    libraryItem = nil
                }
            }
            .fileImporter(isPresented: $isShowingFiles, allowedContentTypes: [.image, .pdf]) { result in
                guard case .success(let url) = result, let target else { return }
                let hasAccess = url.startAccessingSecurityScopedResource()
                defer { if hasAccess { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url) else { return }
                let isPDF = url.pathExtension.lowercased() == "pdf"
                attachments[target] = Attachment(slot: target, data: data, isPDF: isPDF, fileName: url.lastPathComponent)
            }
    }
}

extension View {
    func attachmentPickers(slot: Binding<DocumentSlot?>, attachments: Binding<[DocumentSlot: Attachment]>) -> some View {
        modifier(AttachmentPickers(slot: slot, attachments: attachments))
    }
}

/// System camera (UIKit), for taking a photo directly.
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: CameraPicker

        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
