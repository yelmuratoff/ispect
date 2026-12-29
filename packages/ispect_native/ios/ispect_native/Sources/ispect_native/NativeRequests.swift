import Flutter
import Foundation

final class NativeRequests: @unchecked Sendable {
    struct Capture {
        let requestBodyBytes: Int
        let responseBodyBytes: Int
        let generation: Int
        let since: Date
    }

    static let shared = NativeRequests()

    private static let maxEvents = 256
    private static let maxBytes = 4 * 1024 * 1024

    private let lock = NSLock()
    private var queue: [[String: Any]] = []
    private var bytes = 0
    private var dropped = 0
    private var scheduled = false
    private var inFlight = false
    private var generation = 0
    private var ids = 0
    private var channel: FlutterMethodChannel?
    private var current: Capture?

    var capture: Capture? {
        lock.lock()
        defer { lock.unlock() }
        return current
    }

    func nextId() -> String {
        lock.lock()
        defer { lock.unlock() }
        ids += 1
        return "urlsession-\(ids)"
    }

    func attach(_ messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
        let attached = FlutterMethodChannel(
            name: "ispect_native/requests", binaryMessenger: messenger)
        attached.setMethodCallHandler { [weak self, weak attached] call, result in
            guard call.method == "listen", let self, let attached else {
                return result(FlutterMethodNotImplemented)
            }
            self.listen(attached, arguments: call.arguments)
            result(nil)
        }
        return attached
    }

    func detach(_ detached: FlutterMethodChannel) {
        detached.setMethodCallHandler(nil)
        lock.lock()
        defer { lock.unlock() }
        guard channel === detached else { return }
        channel = nil
        current = nil
        reset()
    }

    func emit(_ event: [String: Any]) {
        lock.lock()
        guard current != nil else { return lock.unlock() }
        queue.append(event)
        bytes += size(event)
        while queue.count > Self.maxEvents || bytes > Self.maxBytes {
            bytes -= size(queue.removeFirst())
            dropped += 1
        }
        lock.unlock()
        schedule()
    }

    private func listen(_ listener: FlutterMethodChannel, arguments: Any?) {
        let limits = arguments as? [String: Any]
        lock.lock()
        defer { lock.unlock() }
        reset()
        channel = listener
        current = Capture(
            requestBodyBytes: limit(limits?["requestBodyBytes"]),
            responseBodyBytes: limit(limits?["responseBodyBytes"]),
            generation: generation,
            since: Date())
    }

    private func limit(_ value: Any?) -> Int {
        min(max((value as? NSNumber)?.intValue ?? 0, 0), Self.maxBytes)
    }

    private func reset() {
        queue = []
        bytes = 0
        dropped = 0
        inFlight = false
        generation += 1
    }

    private func size(_ event: [String: Any]) -> Int {
        (event["body"] as? FlutterStandardTypedData)?.data.count ?? 0
    }

    private func schedule() {
        lock.lock()
        defer { lock.unlock() }
        if scheduled || inFlight || queue.isEmpty { return }
        scheduled = true
        DispatchQueue.main.async { self.flush() }
    }

    private func flush() {
        lock.lock()
        scheduled = false
        guard !inFlight, !queue.isEmpty, let channel else { return lock.unlock() }
        let batch = queue
        let lost = dropped
        let sent = generation
        queue = []
        bytes = 0
        dropped = 0
        inFlight = true
        lock.unlock()
        channel.invokeMethod("events", arguments: ["events": batch, "dropped": lost]) { reply in
            let failed =
                reply is FlutterError || (reply as? NSObject) === FlutterMethodNotImplemented
            self.answered(sent, lost: failed ? batch.count + lost : 0)
        }
    }

    private func answered(_ sent: Int, lost: Int) {
        lock.lock()
        guard sent == generation else { return lock.unlock() }
        inFlight = false
        dropped += lost
        lock.unlock()
        schedule()
    }
}
