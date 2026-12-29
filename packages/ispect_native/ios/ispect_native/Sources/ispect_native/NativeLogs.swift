import Flutter
import Foundation

struct NativeLogEntry {
    private static let maxCharacters = 16_384

    let micros: Int
    let level: String
    let source: String
    let message: String

    init(micros: Int, level: String, source: String, message: String) {
        var text = message
        while text.last?.isNewline == true { text.removeLast() }
        if text.utf16.count > Self.maxCharacters {
            text = String(decoding: text.utf16.prefix(Self.maxCharacters), as: UTF16.self)
        }
        self.micros = micros
        self.level = level
        self.source = source
        self.message = text
    }

    var values: [Any] { [micros, level, source, message] }
}

final class NativeLogs: @unchecked Sendable {
    static let shared = NativeLogs()

    private let queue = EventQueue<NativeLogEntry>(
        maxEvents: 1000,
        maxBytes: 1024 * 1024,
        batchSize: 100,
        sizeOf: { $0.message.utf8.count },
        send: { NativeLogs.shared.send($0, reply: $1) })
    private lazy var output = OutputCapture { [queue] in queue.add($0) }
    private let systemLog = SystemLog()
    private var owner: FlutterMethodChannel?

    func attach(_ messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
        let attached = FlutterMethodChannel(
            name: "ispect_native/logs", binaryMessenger: messenger)
        attached.setMethodCallHandler { [weak self, weak attached] call, result in
            guard let self, let attached else { return result(FlutterMethodNotImplemented) }
            switch call.method {
            case "start":
                let values = call.arguments as? [String: Any]
                self.start(attached, session: values?["session"] as? String ?? "", result: result)
            case "stop":
                self.stop(attached)
                result(nil)
            case "read":
                self.read(result)
            default:
                result(FlutterMethodNotImplemented)
            }
        }
        return attached
    }

    func detach(_ detached: FlutterMethodChannel) {
        detached.setMethodCallHandler(nil)
        stop(detached)
    }

    private func start(
        _ target: FlutterMethodChannel, session: String, result: FlutterResult
    ) {
        owner = target
        queue.open(session)
        if output.start() { return result(nil) }
        owner = nil
        queue.close()
        result(FlutterError(code: "unavailable", message: nil, details: nil))
    }

    private func stop(_ target: FlutterMethodChannel) {
        guard owner === target else { return }
        owner = nil
        output.stop()
        queue.close()
    }

    private func read(_ result: @escaping FlutterResult) {
        systemLog.read { answer in
            switch answer {
            case .success(let snapshot):
                result([
                    "entries": snapshot.entries.map { $0.values },
                    "dropped": snapshot.dropped,
                ] as [String: Any])
            case .failure(let error):
                result(
                    FlutterError(
                        code: "unavailable", message: String(describing: type(of: error)),
                        details: nil))
            }
        }
    }

    private func send(
        _ batch: EventQueue<NativeLogEntry>.Batch,
        reply: @escaping (_ delivered: Bool) -> Void
    ) {
        guard let owner else { return reply(false) }
        let arguments: [String: Any] = [
            "session": batch.session,
            "entries": batch.events.map { $0.values },
            "dropped": batch.dropped,
        ]
        owner.invokeMethod("entries", arguments: arguments) { answer in
            let failed =
                answer is FlutterError || (answer as? NSObject) === FlutterMethodNotImplemented
            reply(!failed)
        }
    }
}
