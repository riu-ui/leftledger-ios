import Foundation
import Vision
import UIKit

/// On-device receipt scanning.
///
/// The photo is processed locally with Apple's Vision text recognition.
/// It is never uploaded, never sent to an external AI service, and never
/// saved to disk by Leftledger — only the transaction fields the user
/// reviews and confirms are stored.
struct ReceiptScanResult {
    var merchant: String = ""
    var date: Date = Date()
    var total: Double = 0
    var rawText: String = ""
    var foundTotal: Bool = false
    var foundDate: Bool = false
}

enum ReceiptScanService {

    /// Recognise text in a receipt image, entirely on this iPhone.
    static func recognizeText(in image: UIImage) async -> String {
        guard let cgImage = image.cgImage else { return "" }
        return await withCheckedContinuation { continuation in
            let lock = NSLock()
            var resumed = false
            let resumeOnce: (String) -> Void = { value in
                lock.lock()
                let shouldResume = !resumed
                resumed = true
                lock.unlock()
                if shouldResume { continuation.resume(returning: value) }
            }
            let request = VNRecognizeTextRequest { request, _ in
                let lines = (request.results as? [VNRecognizedTextObservation] ?? [])
                    .compactMap { $0.topCandidates(1).first?.string }
                resumeOnce(lines.joined(separator: "\n"))
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            request.recognitionLanguages = ["id-ID", "en-US"]
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do { try handler.perform([request]) }
                catch { resumeOnce("") }
            }
        }
    }

    /// Parse merchant / date / total from recognised receipt text.
    /// Indonesian formats first: "Rp 45.000", "TOTAL 286.000",
    /// "16/12/2026", "16 Des 2026". Anything not found stays empty/zero
    /// for the user to fill in — Leftledger never guesses silently.
    static func parse(_ text: String) -> ReceiptScanResult {
        var result = ReceiptScanResult()
        result.rawText = String(text.prefix(4000))
        let lines = text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        // Merchant: first line that looks like a name, not a number/date.
        for line in lines.prefix(6) {
            let letters = line.filter(\.isLetter).count
            if letters >= 3 && parseAmount(line) == nil {
                result.merchant = CategorizationEngine.normalizeMerchant(line)
                break
            }
        }

        // Total: prefer a line labelled total/grand total/jumlah bayar,
        // otherwise the largest amount on the receipt.
        var labelled: Double? = nil
        var largest: Double = 0
        for line in lines {
            guard let amount = parseAmount(line), amount > 0 else { continue }
            largest = max(largest, amount)
            let lower = line.lowercased()
            if lower.contains("total") || lower.contains("jumlah") || lower.contains("bayar") || lower.contains("tagihan") {
                if labelled == nil || amount > (labelled ?? 0) { labelled = amount }
            }
        }
        if let labelled {
            result.total = labelled
            result.foundTotal = true
        } else if largest > 0 {
            result.total = largest
            result.foundTotal = true
        }

        // Date: dd/MM/yyyy, dd-MM-yyyy, or "16 Des 2026" style.
        if let date = parseDate(in: text) {
            result.date = date
            result.foundDate = true
        }
        return result
    }

    /// Extract an Indonesian-formatted amount from one line.
    /// "Rp 1.250.000" -> 1250000, "45.000,50" -> 45000.5, "45000" -> 45000.
    static func parseAmount(_ line: String) -> Double? {
        var s = line
            .replacingOccurrences(of: "Rp", with: " ", options: .caseInsensitive)
            .replacingOccurrences(of: "IDR", with: " ", options: .caseInsensitive)
        // Keep only digits and separators, then take the longest token.
        s = s.replacingOccurrences(of: "[^0-9.,]", with: " ", options: .regularExpression)
        let tokens = s.split(separator: " ").map(String.init).filter { $0.contains(where: \.isNumber) }
        guard let token = tokens.max(by: { $0.count < $1.count }) else { return nil }
        var t = token.trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
        guard t.contains(where: \.isNumber) else { return nil }
        if t.contains(",") && t.contains(".") {
            // 1.250.000,50 — dots are thousands, comma is decimal.
            t = t.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else if t.contains(",") {
            let parts = t.split(separator: ",")
            if parts.count == 2 && parts[1].count <= 2 {
                t = t.replacingOccurrences(of: ",", with: ".")
            } else {
                t = t.replacingOccurrences(of: ",", with: "")
            }
        } else if t.contains(".") {
            let parts = t.split(separator: ".")
            // 45.000 / 1.250.000 — dot groups of 3 are thousands.
            if parts.dropFirst().allSatisfy({ $0.count == 3 }) {
                t = t.replacingOccurrences(of: ".", with: "")
            }
        }
        guard let value = Double(t), value > 0, value <= 1_000_000_000_000 else { return nil }
        return value
    }

    private static func parseDate(in text: String) -> Date? {
        let months: [String: Int] = [
            "jan": 1, "januari": 1, "feb": 2, "februari": 2, "mar": 3, "maret": 3,
            "apr": 4, "april": 4, "mei": 5, "may": 5, "jun": 6, "juni": 6,
            "jul": 7, "juli": 7, "agu": 8, "ags": 8, "agustus": 8, "aug": 8,
            "sep": 9, "september": 9, "okt": 10, "oktober": 10, "oct": 10,
            "nov": 11, "november": 11, "des": 12, "desember": 12, "dec": 12,
        ]
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone.current

        // "16 Des 2026" / "16 Desember 2026"
        let wordPattern = #"(\d{1,2})\s+([A-Za-z]{3,9})\.?\s+(\d{4})"#
        if let regex = try? NSRegularExpression(pattern: wordPattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let dayRange = Range(match.range(at: 1), in: text),
           let monthRange = Range(match.range(at: 2), in: text),
           let yearRange = Range(match.range(at: 3), in: text),
           let day = Int(text[dayRange]),
           let month = months[String(text[monthRange]).lowercased()],
           let year = Int(text[yearRange]),
           let date = cal.date(from: DateComponents(year: year, month: month, day: day)) {
            return date
        }

        // "16/12/2026" or "16-12-2026" — day first (Indonesian convention).
        let numericPattern = #"(\d{1,2})[/-](\d{1,2})[/-](\d{4})"#
        if let regex = try? NSRegularExpression(pattern: numericPattern),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let dayRange = Range(match.range(at: 1), in: text),
           let monthRange = Range(match.range(at: 2), in: text),
           let yearRange = Range(match.range(at: 3), in: text),
           let day = Int(text[dayRange]),
           let month = Int(text[monthRange]),
           let year = Int(text[yearRange]),
           (1...31).contains(day), (1...12).contains(month),
           let date = cal.date(from: DateComponents(year: year, month: month, day: day)) {
            return date
        }
        return nil
    }
}
