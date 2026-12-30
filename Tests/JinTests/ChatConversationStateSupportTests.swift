import XCTest
@testable import Jin

final class ChatConversationStateSupportTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ChatConversationStateSupportTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        if let suiteName {
            defaults.removePersistentDomain(forName: suiteName)
        }
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    /// A key is enough for omp pass, since its models have a voice of their own.
    func testOMPPassSpeechNeedsOnlyAKey() {
        defaults.set(TextToSpeechProvider.ompPass.rawValue, forKey: AppPreferenceKeys.ttsProvider)
        defaults.set(SpeechToTextProvider.ompPass.rawValue, forKey: AppPreferenceKeys.sttProvider)
        var status = ChatConversationStateSupport.resolveExtensionCredentialStatus(defaults: defaults)
        XCTAssertFalse(status.textToSpeechConfigured)
        XCTAssertFalse(status.speechToTextConfigured)

        defaults.set("sk-omp-test", forKey: AppPreferenceKeys.ttsOMPPassAPIKey)
        defaults.set("sk-omp-test", forKey: AppPreferenceKeys.sttOMPPassAPIKey)
        status = ChatConversationStateSupport.resolveExtensionCredentialStatus(defaults: defaults)
        XCTAssertTrue(status.textToSpeechConfigured)
        XCTAssertTrue(status.speechToTextConfigured)
    }

    func testResolveExtensionCredentialStatusRequiresTrimmedElevenLabsVoiceID() {
        defaults.set(TextToSpeechProvider.elevenlabs.rawValue, forKey: AppPreferenceKeys.ttsProvider)
        defaults.set(" test-key ", forKey: AppPreferenceKeys.ttsElevenLabsAPIKey)
        defaults.set(" \n\t ", forKey: AppPreferenceKeys.ttsElevenLabsVoiceID)

        var status = ChatConversationStateSupport.resolveExtensionCredentialStatus(defaults: defaults)
        XCTAssertFalse(status.textToSpeechConfigured)

        defaults.set(" voice-id ", forKey: AppPreferenceKeys.ttsElevenLabsVoiceID)
        status = ChatConversationStateSupport.resolveExtensionCredentialStatus(defaults: defaults)
        XCTAssertTrue(status.textToSpeechConfigured)
    }
}
