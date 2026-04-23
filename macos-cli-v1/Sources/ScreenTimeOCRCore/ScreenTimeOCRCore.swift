import Foundation
import AppKit
import Vision

public struct OCRRect: Equatable, Sendable {
    public let minX: Double
    public let minY: Double
    public let maxX: Double
    public let maxY: Double

    public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
    }

    public var midY: Double { (minY + maxY) / 2 }
    public var height: Double { maxY - minY }
}

public struct OCRObservation: Equatable, Sendable {
    public let text: String
    public let confidence: Double
    public let rect: OCRRect

    public init(text: String, confidence: Double, rect: OCRRect) {
        self.text = text
        self.confidence = confidence
        self.rect = rect
    }
}

public struct ScreenTimeUsageResult: Equatable, Sendable {
    public enum FailureReason: String, Equatable, Sendable {
        case screenNotMatched = "screen_not_matched"
        case dateNotYesterday = "date_not_yesterday"
        case summaryDateMissing = "summary_date_missing"
        case usageNotFound = "usage_not_found"
    }

    public let ok: Bool
    public let dateLabel: String?
    public let usageText: String?
    public let reason: FailureReason?

    public static func success(dateLabel: String, usageText: String) -> ScreenTimeUsageResult {
        ScreenTimeUsageResult(ok: true, dateLabel: dateLabel, usageText: usageText, reason: nil)
    }

    public static func failure(_ reason: FailureReason, dateLabel: String? = nil) -> ScreenTimeUsageResult {
        ScreenTimeUsageResult(ok: false, dateLabel: dateLabel, usageText: nil, reason: reason)
    }
}

public enum ScreenTimeUsageExtractor {
    public static func extract(from observations: [OCRObservation]) -> ScreenTimeUsageResult {
        guard let screenTimeAnchor = screenTimeAnchor(in: observations) else {
            return .failure(.screenNotMatched)
        }

        guard let usageObservation = preferredSummaryUsageObservation(
            in: observations,
            screenTimeAnchor: screenTimeAnchor
        ) else {
            let dateLabel = preferredDateObservationWithoutUsage(
                in: observations,
                screenTimeAnchor: screenTimeAnchor
            ).map { trimmedText($0.text) }
            return .failure(.usageNotFound, dateLabel: dateLabel)
        }

        guard let dateObservation = preferredSummaryDateObservation(
            in: observations,
            screenTimeAnchor: screenTimeAnchor,
            usageObservation: usageObservation
        ) else {
            return .failure(.summaryDateMissing)
        }

        let dateLabel = trimmedText(dateObservation.text)

        guard isYesterdayLabel(dateLabel) else {
            return .failure(.dateNotYesterday, dateLabel: dateLabel)
        }

        return .success(dateLabel: dateLabel, usageText: trimmedText(usageObservation.text))
    }

    private static func screenTimeAnchor(in observations: [OCRObservation]) -> OCRObservation? {
        observations.first {
            let text = normalizedWhitespace($0.text).lowercased()
            return text.contains("스크린타임") || text.contains("screentime")
        }
    }

    private static func preferredSummaryUsageObservation(
        in observations: [OCRObservation],
        screenTimeAnchor: OCRObservation
    ) -> OCRObservation? {
        observations
            .filter { isUsageText($0.text) }
            .filter { isSummaryUsageCandidate($0, anchor: screenTimeAnchor) }
            .sorted { usageScore(candidate: $0, anchor: screenTimeAnchor) < usageScore(candidate: $1, anchor: screenTimeAnchor) }
            .first
    }

    private static func preferredSummaryDateObservation(
        in observations: [OCRObservation],
        screenTimeAnchor: OCRObservation,
        usageObservation: OCRObservation
    ) -> OCRObservation? {
        observations
            .filter(isDateLikeText)
            .filter { !isActionLabel(normalizedWhitespace($0.text).lowercased()) }
            .filter { isSummaryDateCandidate($0, anchor: screenTimeAnchor, usage: usageObservation) }
            .sorted { summaryDateScore(candidate: $0, usage: usageObservation) < summaryDateScore(candidate: $1, usage: usageObservation) }
            .first
    }

    private static func preferredDateObservationWithoutUsage(
        in observations: [OCRObservation],
        screenTimeAnchor: OCRObservation
    ) -> OCRObservation? {
        observations
            .filter(isDateLikeText)
            .filter { !isActionLabel(normalizedWhitespace($0.text).lowercased()) }
            .filter { isLooseDateCandidate($0, anchor: screenTimeAnchor) }
            .sorted { looseDateScore(candidate: $0, anchor: screenTimeAnchor) < looseDateScore(candidate: $1, anchor: screenTimeAnchor) }
            .first
    }

    private static func isDateLikeText(_ observation: OCRObservation) -> Bool {
        let text = normalizedWhitespace(observation.text).lowercased()
        return text.contains("어제")
            || text.contains("오늘")
            || text.contains("yesterday")
            || text.contains("today")
    }

    private static func isYesterdayLabel(_ text: String) -> Bool {
        let value = normalizedWhitespace(text).lowercased()
        return value.contains("어제") || value.contains("yesterday")
    }

    private static func isUsageText(_ text: String) -> Bool {
        let value = normalizedWhitespace(text)
        return value.range(
            of: #"^\d+시간\d+분$|^\d+시간$|^\d+분$|^\d+h(?:our|r|rs)?\d+m(?:in|ins|inute|inutes)?$|^\d+h(?:our|r|rs)?$|^\d+m(?:in|ins|inute|inutes)?$"#,
            options: .regularExpression
        ) != nil
    }

    private static func isSummaryUsageCandidate(_ candidate: OCRObservation, anchor: OCRObservation) -> Bool {
        let verticalDistance = anchor.rect.midY - candidate.rect.midY
        let horizontalDistance = abs(candidate.rect.minX - anchor.rect.minX)
        return verticalDistance > 0 && verticalDistance <= 0.26 && horizontalDistance <= 0.14
    }

    private static func usageScore(candidate: OCRObservation, anchor: OCRObservation) -> Double {
        let verticalDistance = anchor.rect.midY - candidate.rect.midY
        let horizontalDistance = abs(candidate.rect.minX - anchor.rect.minX)
        let heightBonus = candidate.rect.height
        return verticalDistance + horizontalDistance - heightBonus
    }

    private static func isSummaryDateCandidate(
        _ candidate: OCRObservation,
        anchor: OCRObservation,
        usage: OCRObservation
    ) -> Bool {
        let verticalDistance = candidate.rect.midY - usage.rect.midY
        let horizontalDistance = abs(candidate.rect.minX - usage.rect.minX)
        let isBetweenAnchorAndUsage = candidate.rect.midY < anchor.rect.midY && candidate.rect.midY > usage.rect.midY
        return isBetweenAnchorAndUsage
            && verticalDistance <= 0.14
            && horizontalDistance <= 0.18
    }

    private static func summaryDateScore(candidate: OCRObservation, usage: OCRObservation) -> Double {
        let normalized = normalizedWhitespace(candidate.text).lowercased()
        let verticalDistance = candidate.rect.midY - usage.rect.midY
        let horizontalDistance = abs(candidate.rect.minX - usage.rect.minX)
        let calendarPenalty = containsCalendarContext(normalized) ? 0.0 : 10.0
        return calendarPenalty + horizontalDistance + abs(0.08 - verticalDistance)
    }

    private static func isLooseDateCandidate(_ candidate: OCRObservation, anchor: OCRObservation) -> Bool {
        let verticalDistance = anchor.rect.midY - candidate.rect.midY
        let horizontalDistance = abs(candidate.rect.minX - anchor.rect.minX)
        return verticalDistance > 0 && verticalDistance <= 0.18 && horizontalDistance <= 0.18
    }

    private static func looseDateScore(candidate: OCRObservation, anchor: OCRObservation) -> Double {
        let normalized = normalizedWhitespace(candidate.text).lowercased()
        let verticalDistance = anchor.rect.midY - candidate.rect.midY
        let horizontalDistance = abs(candidate.rect.minX - anchor.rect.minX)
        let calendarPenalty = containsCalendarContext(normalized) ? 0.0 : 10.0
        return calendarPenalty + horizontalDistance + abs(0.08 - verticalDistance)
    }

    private static func normalizedWhitespace(_ text: String) -> String {
        text.replacingOccurrences(of: #"\s+"#, with: "", options: .regularExpression)
    }

    private static func trimmedText(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func containsCalendarContext(_ text: String) -> Bool {
        if text.range(of: #"\d"#, options: .regularExpression) != nil {
            return true
        }

        let monthTokens = [
            "jan", "feb", "mar", "apr", "may", "jun",
            "jul", "aug", "sep", "oct", "nov", "dec",
            "january", "february", "march", "april", "june",
            "july", "august", "september", "october", "november", "december",
            "월", "일"
        ]

        return monthTokens.contains { text.contains($0) }
    }

    private static func isActionLabel(_ text: String) -> Bool {
        let compact = normalizedWhitespace(text)
        return compact == "showtoday" || compact == "오늘보기"
    }
}

public enum ScreenTimeImageAnalyzer {
    public struct Analysis: Sendable {
        public let observations: [OCRObservation]
        public let result: ScreenTimeUsageResult

        public init(observations: [OCRObservation], result: ScreenTimeUsageResult) {
            self.observations = observations
            self.result = result
        }
    }

    public static func analyze(imageURL: URL) throws -> ScreenTimeUsageResult {
        try analyzeDetailed(imageURL: imageURL).result
    }

    public static func analyzeDetailed(imageURL: URL) throws -> Analysis {
        let observations = try recognizeText(in: imageURL)
        let result = ScreenTimeUsageExtractor.extract(from: observations)
        return Analysis(observations: observations, result: result)
    }

    private static func recognizeText(in imageURL: URL) throws -> [OCRObservation] {
        guard let image = NSImage(contentsOf: imageURL) else {
            throw NSError(domain: "ScreenTimeImageAnalyzer", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Failed to load image at \(imageURL.path)"
            ])
        }

        var proposedRect = NSRect(origin: .zero, size: image.size)
        guard let cgImage = image.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) else {
            throw NSError(domain: "ScreenTimeImageAnalyzer", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Failed to convert image to CGImage"
            ])
        }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["ko-KR", "en-US"]

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])

        let textObservations = request.results ?? []
        return textObservations.compactMap { observation in
            guard let candidate = observation.topCandidates(1).first else {
                return nil
            }

            let box = observation.boundingBox
            return OCRObservation(
                text: candidate.string,
                confidence: Double(candidate.confidence),
                rect: OCRRect(minX: box.minX, minY: box.minY, maxX: box.maxX, maxY: box.maxY)
            )
        }
    }
}
