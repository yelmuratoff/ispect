import Foundation
import OSLog

final class SystemLog: @unchecked Sendable {
    struct Snapshot {
        let entries: [NativeLogEntry]
        let dropped: Int
    }

    private static let maxEntries = 1000

    private let work = DispatchQueue(
        label: "dev.ispect.ispect_native.system_log", qos: .userInitiated)
    private var last: Date?

    func read(_ completion: @escaping (Result<Snapshot, Error>) -> Void) {
        work.async {
            let answer = Result { try self.snapshot() }
            DispatchQueue.main.async { completion(answer) }
        }
    }

    private func snapshot() throws -> Snapshot {
        let store = try OSLogStore(scope: .currentProcessIdentifier)
        let position = last.map { store.position(date: $0) }
        var kept: [OSLogEntryLog] = []
        var dropped = 0
        var newest = last
        for case let entry as OSLogEntryLog in try store.getEntries(at: position) {
            if let last, entry.date <= last { continue }
            if isSkipped(entry) { continue }
            newest = max(newest ?? entry.date, entry.date)
            kept.append(entry)
            if kept.count == 2 * Self.maxEntries {
                kept.removeFirst(Self.maxEntries)
                dropped += Self.maxEntries
            }
        }
        let excess = max(kept.count - Self.maxEntries, 0)
        kept.removeFirst(excess)
        last = newest
        return Snapshot(entries: kept.map(converted), dropped: dropped + excess)
    }

    private func isSkipped(_ entry: OSLogEntryLog) -> Bool {
        entry.subsystem.hasPrefix("com.apple.")
            || entry.sender == "Flutter"
            || (entry.sender == "Foundation" && entry.subsystem.isEmpty)
            || entry.composedMessage.isEmpty
    }

    private func converted(_ entry: OSLogEntryLog) -> NativeLogEntry {
        NativeLogEntry(
            micros: Int(entry.date.timeIntervalSince1970 * 1_000_000),
            level: level(entry.level),
            source: entry.subsystem.isEmpty
                ? entry.sender : "\(entry.subsystem)/\(entry.category)",
            message: entry.composedMessage)
    }

    private func level(_ level: OSLogEntryLog.Level) -> String {
        switch level {
        case .debug: return "debug"
        case .error: return "error"
        case .fault: return "critical"
        default: return "info"
        }
    }
}
