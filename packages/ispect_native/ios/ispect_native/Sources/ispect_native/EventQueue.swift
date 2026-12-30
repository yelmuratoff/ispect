import Foundation

final class EventQueue<Event>: @unchecked Sendable {
    struct Batch {
        let session: String
        let events: [Event]
        let dropped: Int
    }

    private let maxEvents: Int
    private let maxBytes: Int
    private let batchSize: Int
    private let sizeOf: (Event) -> Int
    private let send: (Batch, @escaping (_ delivered: Bool) -> Void) -> Void
    private let lock = NSLock()
    private var queue: [Event] = []
    private var bytes = 0
    private var dropped = 0
    private var scheduled = false
    private var inFlight = false
    private var generation = 0
    private var session: String?

    init(
        maxEvents: Int, maxBytes: Int, batchSize: Int, sizeOf: @escaping (Event) -> Int,
        send: @escaping (Batch, @escaping (_ delivered: Bool) -> Void) -> Void
    ) {
        self.maxEvents = maxEvents
        self.maxBytes = maxBytes
        self.batchSize = batchSize
        self.sizeOf = sizeOf
        self.send = send
    }

    func open(_ session: String) {
        lock.lock()
        defer { lock.unlock() }
        reset()
        self.session = session
    }

    func close() {
        lock.lock()
        defer { lock.unlock() }
        reset()
        session = nil
    }

    func add(_ event: Event) {
        lock.lock()
        guard session != nil else { return lock.unlock() }
        queue.append(event)
        bytes += sizeOf(event)
        while queue.count > maxEvents || bytes > maxBytes {
            bytes -= sizeOf(queue.removeFirst())
            dropped += 1
        }
        lock.unlock()
        schedule()
    }

    func drop() {
        lock.lock()
        defer { lock.unlock() }
        if session != nil { dropped += 1 }
    }

    private func reset() {
        queue = []
        bytes = 0
        dropped = 0
        inFlight = false
        generation += 1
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
        guard !inFlight, !queue.isEmpty, let session else { return lock.unlock() }
        let batch = Batch(
            session: session, events: Array(queue.prefix(batchSize)), dropped: dropped)
        let sent = generation
        queue.removeFirst(batch.events.count)
        for event in batch.events { bytes -= sizeOf(event) }
        dropped = 0
        inFlight = true
        lock.unlock()
        send(batch) { delivered in
            self.answered(sent, lost: delivered ? 0 : batch.events.count + batch.dropped)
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
