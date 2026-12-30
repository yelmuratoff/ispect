import Foundation

final class OutputCapture: @unchecked Sendable {
    private final class Output {
        let descriptor: Int32
        let source: String
        var original: Int32 = -1
        var reading: Int32 = -1
        var writing: Int32 = -1

        init(_ descriptor: Int32, _ source: String) {
            self.descriptor = descriptor
            self.source = source
        }
    }

    private struct Lines {
        private var pending: [UInt8] = []
        private var skipping = false

        mutating func split(_ bytes: ArraySlice<UInt8>) -> [String] {
            var lines: [String] = []
            var rest = bytes
            while !rest.isEmpty {
                let end = rest.firstIndex(of: UInt8(ascii: "\n"))
                if !skipping {
                    let part = rest[..<(end ?? rest.endIndex)]
                    pending.append(contentsOf: part.prefix(OutputCapture.maxLineBytes - pending.count))
                    if pending.count == OutputCapture.maxLineBytes {
                        lines.append(take())
                        skipping = true
                    }
                }
                guard let end else { break }
                if !skipping { lines.append(take()) }
                skipping = false
                rest = rest[(end + 1)...]
            }
            return lines
        }

        private mutating func take() -> String {
            if pending.last == UInt8(ascii: "\r") { pending.removeLast() }
            let line = String(decoding: pending, as: UTF8.self)
            pending.removeAll(keepingCapacity: true)
            return line
        }
    }

    private static let maxLineBytes = 16_384
    private static let readBytes = 64 * 1024
    private static let skippedPrefix = "flutter: "
    private static let nsLogPrefix = try? NSRegularExpression(
        pattern: #"^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}\.\d{3,6}"#
            + #"(?: ?(?:Z|[+-]\d{2}:?\d{2}))? .+?\[\d+:[0-9a-fA-F]+\] "#)

    private let add: (NativeLogEntry) -> Void
    private let outputs = [Output(STDOUT_FILENO, "stdout"), Output(STDERR_FILENO, "stderr")]
    private let lock = NSLock()
    private var active = false
    private var run = 0

    init(add: @escaping (NativeLogEntry) -> Void) {
        self.add = add
    }

    func start() -> Bool {
        if currentRun() != nil { return true }
        fflush(stdout)
        guard keepOriginals(), makePipes() else { return false }
        setvbuf(stdout, nil, _IOLBF, 0)
        setActive(true)
        for (index, output) in outputs.enumerated() {
            if dup2(output.writing, output.descriptor) < 0 {
                setActive(false)
                restore(outputs.prefix(index))
                return false
            }
        }
        return true
    }

    func stop() {
        if currentRun() == nil { return }
        fflush(stdout)
        setActive(false)
        restore(outputs[...])
    }

    private func keepOriginals() -> Bool {
        for output in outputs {
            if output.original < 0 {
                output.original = dup(output.descriptor)
                if output.original < 0 { return false }
            } else if dup2(output.descriptor, output.original) < 0 {
                return false
            }
        }
        return true
    }

    private func makePipes() -> Bool {
        if outputs.allSatisfy({ $0.writing >= 0 }) { return true }
        var pipes: [[Int32]] = []
        for _ in outputs {
            var ends: [Int32] = [-1, -1]
            guard pipe(&ends) == 0 else {
                for end in pipes.joined() { close(end) }
                return false
            }
            pipes.append(ends)
        }
        for (output, ends) in zip(outputs, pipes) {
            output.reading = ends[0]
            output.writing = ends[1]
            let reading = output.reading
            let original = output.original
            let source = output.source
            let reader = Thread { self.follow(reading, original: original, source: source) }
            reader.name = "ispect-native-\(source)"
            reader.qualityOfService = .userInitiated
            reader.start()
        }
        return true
    }

    private func restore(_ changed: ArraySlice<Output>) {
        for output in changed {
            dup2(output.original, output.descriptor)
        }
    }

    private func setActive(_ value: Bool) {
        lock.lock()
        defer { lock.unlock() }
        active = value
        if value { run += 1 }
    }

    private func currentRun() -> Int? {
        lock.lock()
        defer { lock.unlock() }
        return active ? run : nil
    }

    private func follow(_ reading: Int32, original: Int32, source: String) {
        var buffer = [UInt8](repeating: 0, count: Self.readBytes)
        var lines = Lines()
        var followed = 0
        while true {
            let count = buffer.withUnsafeMutableBytes {
                Darwin.read(reading, $0.baseAddress, $0.count)
            }
            if count < 0 && errno == EINTR { continue }
            if count <= 0 { return }
            pass(buffer[..<count], to: original)
            guard let current = currentRun() else {
                lines = Lines()
                continue
            }
            if current != followed {
                lines = Lines()
                followed = current
            }
            autoreleasepool {
                log(lines.split(buffer[..<count]), from: source)
            }
        }
    }

    private func pass(_ bytes: ArraySlice<UInt8>, to descriptor: Int32) {
        bytes.withUnsafeBytes { raw in
            var offset = 0
            while offset < raw.count {
                let written = Darwin.write(
                    descriptor, raw.baseAddress?.advanced(by: offset), raw.count - offset)
                if written < 0 && errno == EINTR { continue }
                if written <= 0 { return }
                offset += written
            }
        }
    }

    private func log(_ lines: [String], from source: String) {
        let micros = Int(Date().timeIntervalSince1970 * 1_000_000)
        var nsLog: String?

        func emit(_ message: String, _ from: String) {
            if message.isEmpty || message.hasPrefix(Self.skippedPrefix) { return }
            add(NativeLogEntry(micros: micros, level: "info", source: from, message: message))
        }

        func finishNSLog() {
            if let message = nsLog { emit(message, "NSLog") }
            nsLog = nil
        }

        for line in lines where !line.isEmpty {
            if line.hasPrefix(Self.skippedPrefix) {
                finishNSLog()
            } else if let text = textOfNSLog(line) {
                finishNSLog()
                nsLog = text
            } else if source == "stderr", let message = nsLog {
                nsLog = message.isEmpty ? line : "\(message)\n\(line)"
            } else {
                finishNSLog()
                emit(line, source)
            }
        }
        finishNSLog()
    }

    private func textOfNSLog(_ line: String) -> String? {
        let all = NSRange(line.startIndex..., in: line)
        guard let match = Self.nsLogPrefix?.firstMatch(in: line, range: all),
            let prefix = Range(match.range, in: line)
        else { return nil }
        return String(line[prefix.upperBound...])
    }
}
