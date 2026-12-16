import SwiftUI
import SwiftData
import PhotosUI
import VisionKit
import UIKit

/// Scan a paper receipt and turn it into a transaction.
///
/// Privacy: recognition runs on this iPhone with Apple's Vision
/// framework. The photo is never uploaded and never saved by Leftledger —
/// only the fields the user reviews and confirms become a transaction.
struct ReceiptScanView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var accounts: [PayAccount]
    @Query private var rules: [MerchantRule]
    @Query(sort: \PayTransaction.date, order: .reverse) private var transactions: [PayTransaction]

    @State private var showCamera = false
    @State private var photoItem: PhotosPickerItem? = nil
    @State private var isReading = false
    @State private var hasResult = false
    @State private var merchant = ""
    @State private var date = Date()
    @State private var totalText = ""
    @State private var category: PayCategory = .uncategorized
    @State private var accountName = "Primary"
    @State private var rawText = ""
    @State private var message: String? = nil

    private var total: Double { ReceiptScanService.parseAmount(totalText) ?? Double(totalText.filter { $0.isNumber || $0 == "." }) ?? 0 }
    private var isValid: Bool { !merchant.trimmingCharacters(in: .whitespaces).isEmpty && total > 0 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Scan a receipt", systemImage: "doc.viewfinder")
                            .font(.title3.bold()).foregroundStyle(PayTheme.textPrimary)
                        Text("Point the camera at a paper receipt, or pick a photo. Leftledger reads it on this iPhone — the photo is never uploaded and never saved.")
                            .font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                    }
                    .payCard()

                    HStack(spacing: 12) {
                        Button { showCamera = true } label: {
                            Label("Scan with camera", systemImage: "camera.fill")
                                .frame(maxWidth: .infinity).padding()
                                .background(PayTheme.orangeGradient).foregroundStyle(.black).font(.headline)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(!VNDocumentCameraViewController.isSupported)
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Label("Choose photo", systemImage: "photo.on.rectangle")
                                .frame(maxWidth: .infinity).padding()
                                .background(PayTheme.surfaceElevated).foregroundStyle(PayTheme.textPrimary).font(.headline)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                    if !VNDocumentCameraViewController.isSupported {
                        Text("Document scanning is not available on this device — choose a photo instead.")
                            .font(.caption).foregroundStyle(PayTheme.textMuted)
                    }

                    if isReading {
                        HStack(spacing: 10) {
                            ProgressView().tint(PayTheme.orange)
                            Text("Reading receipt on this iPhone…").font(.subheadline).foregroundStyle(PayTheme.textSecondary)
                        }
                        .payCard()
                    }

                    if let message {
                        Text(message).font(.subheadline).foregroundStyle(PayTheme.orange)
                            .padding().background(PayTheme.emeraldSoft)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if hasResult {
                        VStack(alignment: .leading, spacing: 12) {
                            SectionHeader(title: "Check before saving")
                            TextField("Merchant", text: $merchant)
                                .textFieldStyle(.roundedBorder)
                            HStack(spacing: 12) {
                                TextField("Total (IDR)", text: $totalText)
                                    .keyboardType(.numberPad)
                                    .textFieldStyle(.roundedBorder)
                                DatePicker("", selection: $date, displayedComponents: .date)
                                    .labelsHidden()
                            }
                            Picker("Category", selection: $category) {
                                ForEach(PayCategory.allCases.filter { !$0.isIncome }) { c in
                                    Label(c.displayName, systemImage: c.systemImage).tag(c)
                                }
                            }
                            Picker("Card / account", selection: $accountName) {
                                Text("Primary").tag("Primary")
                                ForEach(accounts) { account in
                                    Text(account.name).tag(account.name)
                                }
                            }
                            Text("Correct anything the scan misread — saving teaches Leftledger this merchant's category.")
                                .font(.caption).foregroundStyle(PayTheme.textMuted)
                            Button { save() } label: {
                                Label("Save transaction", systemImage: "checkmark.circle.fill")
                                    .frame(maxWidth: .infinity).padding()
                                    .background(isValid ? AnyShapeStyle(PayTheme.orangeGradient) : AnyShapeStyle(PayTheme.surfaceElevated))
                                    .foregroundStyle(isValid ? .black : PayTheme.textMuted).font(.headline)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .disabled(!isValid)
                        }
                        .payCard()
                    }

                    Label("On-device only · photo not uploaded · photo not saved", systemImage: "lock.shield")
                        .font(.caption).foregroundStyle(PayTheme.textMuted)
                }
                .padding()
            }
            .payScreenBackground()
            .navigationTitle("Scan receipt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .sheet(isPresented: $showCamera) {
                DocumentCameraView { image in
                    showCamera = false
                    if let image { read(image) }
                }
                .ignoresSafeArea()
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { @MainActor in
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        read(image)
                    } else {
                        message = "Could not load that photo."
                    }
                    photoItem = nil
                }
            }
        }
    }

    private func read(_ image: UIImage) {
        isReading = true
        message = nil
        Task { @MainActor in
            let text = await ReceiptScanService.recognizeText(in: image)
            isReading = false
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                message = "No text found on that receipt. Try better light, or fill the fields in manually below."
                hasResult = true
                return
            }
            let parsed = ReceiptScanService.parse(text)
            merchant = parsed.merchant
            date = parsed.date
            totalText = parsed.total > 0 ? String(Int(parsed.total)) : ""
            rawText = parsed.rawText
            category = CategorizationEngine.categorize(
                merchant: parsed.merchant, rawDescription: parsed.rawText,
                learned: rules, kind: .expense).category
            hasResult = true
            if !parsed.foundTotal {
                message = "Leftledger could not find the total — please type it in."
            }
        }
    }

    private func save() {
        let cleanMerchant = merchant.trimmingCharacters(in: .whitespaces)
        let fingerprint = DuplicateDetector.fingerprint(
            date: date, amount: total, merchant: cleanMerchant, accountName: accountName)
        let duplicate = transactions.contains {
            $0.fingerprint == fingerprint ||
            DuplicateDetector.isFuzzyDuplicate(candidateDate: date, candidateAmount: total,
                                              candidateMerchant: cleanMerchant, existing: $0)
        }
        if duplicate {
            message = "This looks like a duplicate of a transaction already in Leftledger — not saved twice."
            return
        }
        let tx = PayTransaction(
            date: date, merchant: cleanMerchant,
            rawDescription: String(rawText.prefix(200)),
            amount: total, kind: .expense, category: category,
            currencyCode: "IDR", source: .receiptScan,
            syncStatus: category == .uncategorized ? .needsReview : .imported,
            accountName: accountName, fingerprint: fingerprint)
        context.insert(tx)
        if category != .uncategorized {
            ImportService.recordCorrection(merchant: cleanMerchant, category: category,
                                           context: context, existingRules: rules)
        }
        try? context.save()
        dismiss()
    }
}

/// VisionKit document camera (edge detection + perspective correction),
/// the same scanner as Apple's Notes app.
struct DocumentCameraView: UIViewControllerRepresentable {
    var onFinish: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: (UIImage?) -> Void
        init(onFinish: @escaping (UIImage?) -> Void) { self.onFinish = onFinish }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            let image = scan.pageCount > 0 ? scan.imageOfPage(at: 0) : nil
            onFinish(image)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish(nil)
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFailWithError error: Error) {
            onFinish(nil)
        }
    }
}
