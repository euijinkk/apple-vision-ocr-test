import Foundation
import ScreenTimeOCRCore

struct CLIError: LocalizedError {
    let message: String

    var errorDescription: String? { message }
}

struct RunReport: Encodable {
    struct ResultReport: Encodable {
        let ok: Bool
        let dateLabel: String?
        let usageText: String?
        let reason: String?
    }

    let run: Int
    let elapsedSeconds: Double
    let result: ResultReport
}

struct CLIReport: Encodable {
    let imagePath: String
    let repeatCount: Int
    let runs: [RunReport]
}

func parseArguments() throws -> (imageURL: URL, repeatCount: Int) {
    let args = Array(CommandLine.arguments.dropFirst())
    guard let imagePath = args.first else {
        throw CLIError(message: "usage: ScreenTimeOCRCLI <image-path> [--repeat N]")
    }

    var repeatCount = 1
    var index = 1
    while index < args.count {
        switch args[index] {
        case "--repeat":
            let valueIndex = index + 1
            guard valueIndex < args.count, let value = Int(args[valueIndex]), value > 0 else {
                throw CLIError(message: "--repeat requires a positive integer")
            }
            repeatCount = value
            index += 2
        default:
            throw CLIError(message: "unknown argument: \(args[index])")
        }
    }

    return (URL(fileURLWithPath: imagePath), repeatCount)
}

func makeRunReport(run: Int, analysis: ScreenTimeImageAnalyzer.Analysis, elapsedSeconds: Double) -> RunReport {
    RunReport(
        run: run,
        elapsedSeconds: elapsedSeconds,
        result: .init(
            ok: analysis.result.ok,
            dateLabel: analysis.result.dateLabel,
            usageText: analysis.result.usageText,
            reason: analysis.result.reason?.rawValue
        )
    )
}

do {
    let options = try parseArguments()
    var reports: [RunReport] = []

    for run in 1...options.repeatCount {
        let start = Date()
        let analysis = try ScreenTimeImageAnalyzer.analyzeDetailed(imageURL: options.imageURL)
        let elapsedSeconds = Date().timeIntervalSince(start)
        reports.append(makeRunReport(run: run, analysis: analysis, elapsedSeconds: elapsedSeconds))
    }

    let report = CLIReport(
        imagePath: options.imageURL.path,
        repeatCount: options.repeatCount,
        runs: reports
    )

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    let data = try encoder.encode(report)
    FileHandle.standardOutput.write(data)
    FileHandle.standardOutput.write(Data("\n".utf8))
} catch {
    FileHandle.standardError.write(Data("error: \((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)\n".utf8))
    exit(1)
}
