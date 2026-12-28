//
//  LatestValueSender.swift
//  Recito
//
//  Delivers the newest value to something that may stall or ignore it. A stalled
//  delivery never holds up a newer value, and an ignored one is tried again.
//

import Foundation

@MainActor
final class LatestValueSender<Value: Equatable> {
    /// Seconds before each check; the last one repeats. Spaced out because iOS
    /// limits how often a Live Activity may update.
    nonisolated static var defaultDelays: [TimeInterval] { [2, 5, 10, 20] }

    private let delays: [TimeInterval]
    private let deliver: @MainActor (Value) async -> Void
    private let isDelivered: @MainActor (Value) -> Bool
    private let onRetry: (Int) -> Void
    private var check: Task<Void, Never>?

    init(
        delays: [TimeInterval] = LatestValueSender.defaultDelays,
        deliver: @escaping @MainActor (Value) async -> Void,
        isDelivered: @escaping @MainActor (Value) -> Bool,
        onRetry: @escaping (Int) -> Void = { _ in }
    ) {
        self.delays = delays
        self.deliver = deliver
        self.isDelivered = isDelivered
        self.onRetry = onRetry
    }

    func send(_ value: Value) {
        check?.cancel()
        start(value)
        check = Task { [weak self] in
            var attempt = 0
            while let delay = self?.delay(attempt) {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled, let self, !self.isDelivered(value) else { return }
                attempt += 1
                self.onRetry(attempt)
                self.start(value)
            }
        }
    }

    func cancel() {
        check?.cancel()
        check = nil
    }

    private func delay(_ attempt: Int) -> TimeInterval? { attempt < delays.count ? delays[attempt] : delays.last }

    /// Not awaited: a delivery that never returns must not block the next.
    private func start(_ value: Value) {
        let deliver = deliver
        Task { await deliver(value) }
    }
}
