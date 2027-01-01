//
//  LatestValueSenderTests.swift
//  RecitoTests
//

import Foundation
import Testing
@testable import Recito

@MainActor
struct LatestValueSenderTests {
    private final class Screen {
        var shown = ""
        var tries: [String] = []
        var refusals = 0
        var stalls = false
    }

    private func sender(_ screen: Screen) -> LatestValueSender<String> {
        LatestValueSender(delays: [0.02], deliver: { value in
            screen.tries.append(value)
            if screen.stalls {
                screen.stalls = false
                try? await Task.sleep(nanoseconds: 60_000_000_000)
            } else if screen.refusals > 0 {
                screen.refusals -= 1
            } else {
                screen.shown = value
            }
        }, isDelivered: { screen.shown == $0 })
    }

    private func wait(until done: () -> Bool) async {
        for _ in 0..<200 where !done() { try? await Task.sleep(nanoseconds: 10_000_000) }
    }

    @Test func refusedValueIsSentAgainUntilItShows() async {
        let screen = Screen()
        screen.refusals = 2
        let sender = sender(screen)
        sender.send("a")
        await wait { screen.shown == "a" }
        #expect(screen.tries == ["a", "a", "a"])
        try? await Task.sleep(nanoseconds: 80_000_000)
        #expect(screen.tries.count == 3, "stops once shown")
    }

    @Test func stalledValueDoesNotBlockTheNext() async {
        let screen = Screen()
        screen.stalls = true
        let sender = sender(screen)
        sender.send("a")
        await wait { screen.tries == ["a"] }
        sender.send("b")
        await wait { screen.shown == "b" }
        #expect(screen.shown == "b")
    }

    @Test func cancelStopsRetrying() async {
        let screen = Screen()
        screen.refusals = 100
        let sender = sender(screen)
        sender.send("a")
        await wait { screen.tries.count >= 2 }
        sender.cancel()
        let count = screen.tries.count
        try? await Task.sleep(nanoseconds: 80_000_000)
        #expect(screen.tries.count == count)
    }
}
