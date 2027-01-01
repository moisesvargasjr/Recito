import Foundation
import Testing
@testable import Recito

@MainActor
struct SFSpeechSourceTests {
    @Test func saysWhyItWillNotListen() {
        let error: Error = SFSpeechSource.SpeechError.needsServer
        #expect(error.localizedDescription.contains("without sending audio to Apple"))
    }
}
