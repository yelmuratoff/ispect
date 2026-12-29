import Foundation
import MetricKit

final class DiagnosticReports: NSObject, MXMetricManagerSubscriber {
    private let send: (String) -> Void
    private var listening = false
    private var manager: AnyObject?

    init(send: @escaping (String) -> Void) {
        self.send = send
        super.init()
    }

    func listen() {
        if listening { return }
        listening = true
        #if canImport(StateReporting)
            if #available(iOS 27.0, *) {
                listenToMetricManager()
                return
            }
        #endif
        MXMetricManager.shared.add(self)
    }

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            deliver(payload.jsonRepresentation())
        }
    }

    #if canImport(StateReporting)
        @available(iOS 27.0, *)
        private func listenToMetricManager() {
            let manager = MetricManager()
            self.manager = manager
            Task.detached { [weak self] in
                let encoder = JSONEncoder()
                for await report in manager.diagnosticReports {
                    if let data = try? encoder.encode(report) {
                        self?.deliver(data)
                    }
                }
            }
        }
    #endif

    private func deliver(_ data: Data) {
        guard let json = String(data: data, encoding: .utf8) else { return }
        DispatchQueue.main.async { [send] in send(json) }
    }
}
