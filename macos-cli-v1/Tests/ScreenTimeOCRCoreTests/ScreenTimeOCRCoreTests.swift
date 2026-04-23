import Testing
import Foundation
@testable import ScreenTimeOCRCore

struct ScreenTimeOCRCoreTests {
    @Test
    func extractsYesterdaySummaryUsageAndIgnoresAppListTime() {
        let observations: [OCRObservation] = [
            .init(text: "스크린 타임", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.70, maxX: 0.32, maxY: 0.74)),
            .init(text: "어제, 4월 22일", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.61, maxX: 0.38, maxY: 0.66)),
            .init(text: "4시간 2분", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.50, maxX: 0.42, maxY: 0.60)),
            .init(text: "Safari", confidence: 0.99, rect: .init(minX: 0.15, minY: 0.12, maxX: 0.30, maxY: 0.17)),
            .init(text: "2시간 9분", confidence: 0.99, rect: .init(minX: 0.68, minY: 0.12, maxX: 0.84, maxY: 0.16))
        ]

        let result = ScreenTimeUsageExtractor.extract(from: observations)

        #expect(result == .success(dateLabel: "어제, 4월 22일", usageText: "4시간 2분"))
    }

    @Test
    func rejectsWhenDateIsNotYesterday() {
        let observations: [OCRObservation] = [
            .init(text: "스크린 타임", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.70, maxX: 0.32, maxY: 0.74)),
            .init(text: "오늘, 4월 23일", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.61, maxX: 0.38, maxY: 0.66)),
            .init(text: "4시간 2분", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.50, maxX: 0.42, maxY: 0.60))
        ]

        let result = ScreenTimeUsageExtractor.extract(from: observations)

        #expect(result == .failure(.dateNotYesterday, dateLabel: "오늘, 4월 23일"))
    }

    @Test
    func failsWhenSummaryUsageIsMissing() {
        let observations: [OCRObservation] = [
            .init(text: "스크린 타임", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.70, maxX: 0.32, maxY: 0.74)),
            .init(text: "어제, 4월 22일", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.61, maxX: 0.38, maxY: 0.66)),
            .init(text: "Safari", confidence: 0.99, rect: .init(minX: 0.15, minY: 0.12, maxX: 0.30, maxY: 0.17)),
            .init(text: "2시간 9분", confidence: 0.99, rect: .init(minX: 0.68, minY: 0.12, maxX: 0.84, maxY: 0.16))
        ]

        let result = ScreenTimeUsageExtractor.extract(from: observations)

        #expect(result == .failure(.usageNotFound, dateLabel: "어제, 4월 22일"))
    }

    @Test
    func analyzesFixtureImage() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let imageURL = packageRoot
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures")
            .appendingPathComponent("legacy_ko.png")

        let result = try ScreenTimeImageAnalyzer.analyze(imageURL: imageURL)

        #expect(result == .success(dateLabel: "어제, 4월 22일", usageText: "4시간 2분"))
    }

    @Test
    func analyzesEnglishFixtureImage() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let imageURL = packageRoot
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures")
            .appendingPathComponent("legacy_en.png")

        let result = try ScreenTimeImageAnalyzer.analyze(imageURL: imageURL)

        #expect(result == .success(dateLabel: "Yesterday, April 22", usageText: "4h 2m"))
    }

    @Test
    func analyzesIOS26KoreanFixtureImage() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let imageURL = packageRoot
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures")
            .appendingPathComponent("ios26_ko.png")

        let result = try ScreenTimeImageAnalyzer.analyze(imageURL: imageURL)

        #expect(result == .success(dateLabel: "어제, 4월 22일", usageText: "15시간 2분"))
    }

    @Test
    func rejectsEnglishTodayFixtureImage() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let imageURL = packageRoot
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures")
            .appendingPathComponent("legacy_en_today.png")

        let result = try ScreenTimeImageAnalyzer.analyze(imageURL: imageURL)

        #expect(result == .failure(.dateNotYesterday, dateLabel: "Today, April 23"))
    }

    @Test
    func rejectsIOS26KoreanTodayFixtureImage() throws {
        let packageRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let imageURL = packageRoot
            .deletingLastPathComponent()
            .appendingPathComponent("fixtures")
            .appendingPathComponent("ios26_ko_today.png")

        let result = try ScreenTimeImageAnalyzer.analyze(imageURL: imageURL)

        #expect(result == .failure(.summaryDateMissing))
    }

    @Test
    func ignoresUpdatedTodayLabelWhenSummaryDateIsMissing() {
        let observations: [OCRObservation] = [
            .init(text: "스크린 타임", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.70, maxX: 0.32, maxY: 0.74)),
            .init(text: "6시간 35분", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.56, maxX: 0.42, maxY: 0.66)),
            .init(text: "오늘 오후 10:34에 업데이트됨", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.30, maxX: 0.40, maxY: 0.34))
        ]

        let result = ScreenTimeUsageExtractor.extract(from: observations)

        #expect(result == .failure(.summaryDateMissing))
    }

    @Test
    func extractsEnglishYesterdaySummaryUsage() {
        let observations: [OCRObservation] = [
            .init(text: "Screen Time", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.70, maxX: 0.32, maxY: 0.74)),
            .init(text: "Yesterday, Apr 22", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.61, maxX: 0.40, maxY: 0.66)),
            .init(text: "4 hr 2 min", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.50, maxX: 0.42, maxY: 0.60)),
            .init(text: "Safari", confidence: 0.99, rect: .init(minX: 0.15, minY: 0.12, maxX: 0.30, maxY: 0.17)),
            .init(text: "2 hr 9 min", confidence: 0.99, rect: .init(minX: 0.68, minY: 0.12, maxX: 0.84, maxY: 0.16))
        ]

        let result = ScreenTimeUsageExtractor.extract(from: observations)

        #expect(result == .success(dateLabel: "Yesterday, Apr 22", usageText: "4 hr 2 min"))
    }

    @Test
    func rejectsEnglishTodaySummaryForYesterdayOnlyRule() {
        let observations: [OCRObservation] = [
            .init(text: "Screen Time", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.70, maxX: 0.32, maxY: 0.74)),
            .init(text: "Today, Apr 23", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.61, maxX: 0.40, maxY: 0.66)),
            .init(text: "4 hr 2 min", confidence: 0.99, rect: .init(minX: 0.10, minY: 0.50, maxX: 0.42, maxY: 0.60))
        ]

        let result = ScreenTimeUsageExtractor.extract(from: observations)

        #expect(result == .failure(.dateNotYesterday, dateLabel: "Today, Apr 23"))
    }
}
