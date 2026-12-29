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
    private let queue = EventQueue<[String: Any]>(
        maxEvents: NativeRequests.maxEvents,
        maxBytes: NativeRequests.maxBytes,
        batchSize: NativeRequests.maxEvents,
        sizeOf: { ($0["body"] as? FlutterStandardTypedData)?.data.count ?? 0 },
        send: { NativeRequests.shared.send($0, reply: $1) })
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
        generation += 1
        queue.close()
    }

    func emit(_ event: [String: Any]) {
        queue.add(event)
    }

    private func listen(_ listener: FlutterMethodChannel, arguments: Any?) {
        let values = arguments as? [String: Any]
        lock.lock()
        defer { lock.unlock() }
        generation += 1
        queue.open(values?["session"] as? String ?? "")
        channel = listener
        current = Capture(
            requestBodyBytes: limit(values?["requestBodyBytes"]),
            responseBodyBytes: limit(values?["responseBodyBytes"]),
            generation: generation,
            since: Date())
    }

    private func limit(_ value: Any?) -> Int {
        min(max((value as? NSNumber)?.intValue ?? 0, 0), Self.maxBytes)
    }

    private func send(
        _ batch: EventQueue<[String: Any]>.Batch,
        reply: @escaping (_ delivered: Bool) -> Void
    ) {
        lock.lock()
        let target = channel
        lock.unlock()
        guard let target else { return reply(false) }
        let arguments: [String: Any] = [
            "session": batch.session,
            "events": batch.events,
            "dropped": batch.dropped,
        ]
        target.invokeMethod("events", arguments: arguments) { answer in
            let failed =
                answer is FlutterError || (answer as? NSObject) === FlutterMethodNotImplemented
            reply(!failed)
        }
    }
}
