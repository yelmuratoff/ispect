import Foundation

/// Logs the requests of a `URLSession` to ISpect. Make it the delegate of the
/// session and pass the delegate of the app to `init(forwardingTo:)`.
public final class ISpectURLSessionDelegate: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let inner: (NSObject & URLSessionDelegate)?
    private let lock = NSLock()
    private var exchanges: [ObjectIdentifier: Exchange] = [:]

    /// Creates a hook that passes every delegate call on to `inner`.
    public init(forwardingTo inner: (NSObject & URLSessionDelegate)? = nil) {
        self.inner = inner
    }

    /// Answers for the selectors of the hook and of the delegate of the app.
    public override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || inner?.responds(to: selector) == true
    }

    /// Hands the selectors that the hook does not implement to the delegate of the app.
    public override func forwardingTarget(for selector: Selector!) -> Any? {
        inner?.responds(to: selector) == true ? inner : nil
    }

    /// Creates a data task like `URLSession.dataTask(with:completionHandler:)`
    /// whose response body is logged.
    public func dataTask(
        in session: URLSession, with request: URLRequest,
        completionHandler: @escaping (Data?, URLResponse?, Error?) -> Void
    ) -> URLSessionDataTask {
        let key = TaskKey()
        let handler = Unchecked(value: completionHandler)
        let task = session.dataTask(with: request) { data, response, error in
            if let id = key.value {
                self.completed(id, data: data, response: response, error: error)
            }
            handler.value(data, response, error)
        }
        if session.delegate === self, let capture = NativeRequests.shared.capture {
            lock.lock()
            openExchange(for: task, capture: capture).wrapped = true
            lock.unlock()
            key.value = ObjectIdentifier(task)
        }
        return task
    }

    /// Loads a request like `URLSession.data(for:)` and logs its response body.
    public func data(
        in session: URLSession, for request: URLRequest
    ) async throws -> (Data, URLResponse) {
        let running = RunningTask()
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { next in
                running.start(
                    dataTask(in: session, with: request) { data, response, error in
                        if let error {
                            next.resume(throwing: error)
                        } else if let response {
                            next.resume(returning: (data ?? Data(), response))
                        } else {
                            next.resume(throwing: URLError(.badServerResponse))
                        }
                    })
            }
        } onCancel: {
            running.cancel()
        }
    }

    /// Logs the request of a new task.
    @available(iOS 16.0, *)
    public func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        if let capture = NativeRequests.shared.capture {
            sendRequest(task, capture: capture)
        }
        (inner as? URLSessionTaskDelegate)?.urlSession?(session, didCreateTask: task)
    }

    /// Copies a part of a response body.
    public func urlSession(
        _ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data
    ) {
        receive(data, of: dataTask)
        (inner as? URLSessionDataDelegate)?
            .urlSession?(session, dataTask: dataTask, didReceive: data)
    }

    /// Logs the outcome of a task.
    public func urlSession(
        _ session: URLSession, task: URLSessionTask,
        didFinishCollecting metrics: URLSessionTaskMetrics
    ) {
        finish(task, interval: metrics.taskInterval)
        (inner as? URLSessionTaskDelegate)?
            .urlSession?(session, task: task, didFinishCollecting: metrics)
    }

    private func openExchange(
        for task: URLSessionTask, capture: NativeRequests.Capture
    ) -> Exchange {
        let key = ObjectIdentifier(task)
        if let exchange = exchanges[key], exchange.task === task { return exchange }
        exchanges = exchanges.filter { $0.value.task != nil }
        let exchange = Exchange(id: NativeRequests.shared.nextId(), task: task, capture: capture)
        exchanges[key] = exchange
        return exchange
    }

    private func sendRequest(_ task: URLSessionTask, capture: NativeRequests.Capture) {
        guard let request = task.originalRequest, let url = request.url,
            let scheme = url.scheme?.lowercased(),
            ["http", "https", "ws", "wss"].contains(scheme)
        else { return }
        lock.lock()
        let exchange = openExchange(for: task, capture: capture)
        let sent = exchange.sentGeneration == capture.generation
        exchange.sentGeneration = capture.generation
        lock.unlock()
        if sent { return }

        let type = request.value(forHTTPHeaderField: "Content-Type")
        var event: [String: Any] = [
            "event": "request",
            "id": exchange.id,
            "source": "urlsession",
            "method": request.httpMethod ?? "GET",
            "url": url.absoluteString,
            "headers": (request.allHTTPHeaderFields ?? [:]).map { [$0.key, $0.value] },
            "overflowed": false,
        ]
        event["contentType"] = type
        if let body = request.httpBody {
            var copy = BodyCopy(type: type, limit: capture.requestBodyBytes)
            copy.add(body)
            event["body"] = copy.bytes
            event["overflowed"] = copy.overflowed
            event["length"] = copy.length
        } else {
            let unknown = request.httpBodyStream != nil || task is URLSessionUploadTask
            event["length"] = unknown ? -1 : 0
        }
        NativeRequests.shared.emit(event)
    }

    private func receive(_ data: Data, of task: URLSessionDataTask) {
        var lateCapture: NativeRequests.Capture?
        if #unavailable(iOS 16.0) {
            lateCapture = NativeRequests.shared.capture
        }
        lock.lock()
        defer { lock.unlock() }
        if let lateCapture { _ = openExchange(for: task, capture: lateCapture) }
        guard let exchange = exchanges[ObjectIdentifier(task)], exchange.task === task else {
            return
        }
        if exchange.body == nil {
            exchange.body = BodyCopy(
                type: contentType(task.response), limit: exchange.capture.responseBodyBytes)
        }
        exchange.body?.add(data)
    }

    private func completed(
        _ key: ObjectIdentifier, data: Data?, response: URLResponse?, error: Error?
    ) {
        lock.lock()
        guard let exchange = exchanges[key] else { return lock.unlock() }
        var body: BodyCopy?
        if let data, error == nil {
            var copy = BodyCopy(
                type: contentType(response), limit: exchange.capture.responseBodyBytes)
            copy.add(data)
            body = copy
        }
        let completion = Completion(body: body, error: error)
        guard let send = exchange.send else {
            exchange.completion = completion
            return lock.unlock()
        }
        exchanges[key] = nil
        lock.unlock()
        send(completion)
    }

    private func finish(_ task: URLSessionTask, interval: DateInterval) {
        let key = ObjectIdentifier(task)
        let capture = NativeRequests.shared.capture
        if let capture { sendRequest(task, capture: capture) }
        lock.lock()
        guard let capture, let exchange = exchanges[key], exchange.task === task,
            exchange.sentGeneration == capture.generation
        else {
            exchanges[key] = nil
            return lock.unlock()
        }
        let id = exchange.id
        let received = exchange.body
        let partial = interval.start < capture.since
        let micros = Int(interval.duration * 1_000_000)
        let send: (Completion?) -> Void = { completion in
            self.sendOutcome(
                task, id: id, body: partial ? nil : completion?.body ?? received,
                error: completion?.error ?? task.error, micros: micros)
        }
        if exchange.wrapped && exchange.completion == nil {
            exchange.send = send
            return lock.unlock()
        }
        let completion = exchange.completion
        exchanges[key] = nil
        lock.unlock()
        send(completion)
    }

    private func sendOutcome(
        _ task: URLSessionTask, id: String, body: BodyCopy?, error: Error?, micros: Int
    ) {
        let response = task.response as? HTTPURLResponse
        var event: [String: Any] = ["id": id, "micros": micros]
        event["status"] = response?.statusCode
        if let response, error == nil || response.statusCode == 101 {
            event["event"] = "response"
            event["headers"] = response.allHeaderFields.map { ["\($0.key)", "\($0.value)"] }
            event["contentType"] = contentType(response)
            event["body"] = body?.bytes
            event["overflowed"] = body?.overflowed ?? false
            event["length"] = body?.length ?? Int(task.countOfBytesReceived)
            event["complete"] = true
        } else {
            let failure = (error ?? URLError(.badServerResponse)) as NSError
            event["event"] = "failure"
            event["error"] = "\(failure.domain) \(failure.code)"
            event["message"] = failure.localizedDescription
        }
        NativeRequests.shared.emit(event)
    }

    private func contentType(_ response: URLResponse?) -> String? {
        (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type")
    }
}

private struct Completion {
    let body: BodyCopy?
    let error: Error?
}

private final class Exchange {
    let id: String
    let capture: NativeRequests.Capture
    weak var task: URLSessionTask?
    var sentGeneration: Int?
    var body: BodyCopy?
    var wrapped = false
    var completion: Completion?
    var send: ((Completion?) -> Void)?

    init(id: String, task: URLSessionTask, capture: NativeRequests.Capture) {
        self.id = id
        self.task = task
        self.capture = capture
    }
}

private final class TaskKey: @unchecked Sendable {
    var value: ObjectIdentifier?
}

private struct Unchecked<Value>: @unchecked Sendable {
    let value: Value
}

private final class RunningTask: @unchecked Sendable {
    private let lock = NSLock()
    private var task: URLSessionTask?
    private var cancelled = false

    func start(_ task: URLSessionTask) {
        lock.lock()
        self.task = task
        let cancelled = cancelled
        lock.unlock()
        task.resume()
        if cancelled { task.cancel() }
    }

    func cancel() {
        lock.lock()
        cancelled = true
        let task = task
        lock.unlock()
        task?.cancel()
    }
}
