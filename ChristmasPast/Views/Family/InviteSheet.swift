import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// "Invite Family": the tree's one invite link, to text, email or AirDrop, plus a code to scan in person.
struct InviteSheet: View {
    @ObservedObject var tree: Tree
    @Environment(\.dismiss) private var dismiss

    @State private var url: URL?
    @State private var failure: String?
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    Text("Send this link to your family. They open it on their iPhone or iPad, tap their ornament, and they\u{2019}re in.")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 8)

                    codeCard
                        .padding(.top, 22)

                    if let url {
                        ShareLink(
                            item: url,
                            subject: Text(tree.name ?? "Our Christmas Tree"),
                            message: Text("Join \(tree.name ?? "our family Christmas tree") in Christmas Past and add your photos:")
                        ) {
                            Label("Send the Link", systemImage: "square.and.arrow.up")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.headerText)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Theme.navyButton, in: RoundedRectangle(cornerRadius: 14))
                        }
                        .padding(.top, 22)

                        Button {
                            UIPasteboard.general.url = url
                            withAnimation { copied = true }
                        } label: {
                            Label(copied ? "Copied" : "Copy Link", systemImage: copied ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(Theme.paper, in: RoundedRectangle(cornerRadius: 14))
                                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardBorder))
                        }
                        .padding(.top, 10)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        InviteNote(systemImage: "key", text: "The link works like a key to the tree. Only send it to family.")
                        InviteNote(systemImage: "iphone", text: "They\u{2019}ll need an iPhone or iPad signed into iCloud. No accounts or passwords.")
                        InviteNote(systemImage: "person.2", text: "One link for everyone. Husbands and wives each open it on their own phone.")
                    }
                    .padding(.top, 26)
                }
                .padding(20)
            }
            .foregroundStyle(Theme.ink)
            .background(Theme.page.ignoresSafeArea())
            .navigationTitle("Invite Family")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.fontWeight(.semibold)
                }
            }
        }
        .tint(Theme.ink)
        .preferredColorScheme(.light)
        .task { await loadLink() }
    }

    @ViewBuilder
    private var codeCard: some View {
        VStack(spacing: 12) {
            ZStack {
                if let url, let code = QRCode.image(for: url.absoluteString) {
                    Image(uiImage: code)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .accessibilityLabel("Invite code to scan")
                } else if let failure {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.icloud")
                            .font(.system(size: 30))
                            .foregroundStyle(Theme.muted)
                        Text(failure)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                        Button("Try Again") { Task { await loadLink() } }
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .padding(8)
                } else {
                    VStack(spacing: 12) {
                        ProgressView()
                        Text("Making your link…")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                    }
                }
            }
            .frame(width: 200, height: 200)

            Text("Or have them scan this with their iPhone\u{2019}s Camera")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.cardBorder))
    }

    private func loadLink() async {
        failure = nil
        do {
            let thumbnail = ImageRenderer(content: MiniTreeIcon(size: 120)).uiImage?.pngData()
            url = try await PersistenceController.shared.inviteURL(for: tree, thumbnail: thumbnail)
        } catch let error as PersistenceController.SharingError {
            failure = error.errorDescription
        } catch {
            print("Making the invite link failed: \(error)")
            failure = "Couldn\u{2019}t make the link. Check that you\u{2019}re online and signed into iCloud."
        }
    }
}

private struct InviteNote: View {
    let systemImage: String
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.brown)
                .frame(width: 20)
            Text(text)
                .font(.system(size: 14))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

enum QRCode {
    /// A crisp black-on-white code; scale it up with `.interpolation(.none)`.
    static func image(for text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}
