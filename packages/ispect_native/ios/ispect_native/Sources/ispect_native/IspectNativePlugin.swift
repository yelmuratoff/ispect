import Flutter
import Foundation

public class IspectNativePlugin: NSObject, FlutterPlugin {
    private let channel: FlutterMethodChannel

    private lazy var reports = DiagnosticReports { [weak self] json in
        self?.channel.invokeMethod("report", arguments: json)
    }

    private init(channel: FlutterMethodChannel) {
        self.channel = channel
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "ispect_native", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(IspectNativePlugin(channel: channel), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "open":
            open(result)
        case "listen":
            reports.listen()
            result(nil)
        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func open(_ result: FlutterResult) {
        do {
            var directory = try FileManager.default
                .url(
                    for: .applicationSupportDirectory, in: .userDomainMask,
                    appropriateFor: nil, create: true
                )
                .appendingPathComponent("ispect_native", isDirectory: true)
            try FileManager.default.createDirectory(
                at: directory, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try directory.setResourceValues(values)
            result([
                "directory": directory.path,
                "pid": Int(ProcessInfo.processInfo.processIdentifier),
            ])
        } catch {
            result(
                FlutterError(
                    code: "unavailable", message: String(describing: type(of: error)),
                    details: nil))
        }
    }
}
