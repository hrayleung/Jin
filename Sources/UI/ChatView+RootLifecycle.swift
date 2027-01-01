import SwiftUI

extension ChatView {

    func chatLifecycle<Content: View>(_ content: Content) -> some View {
        content
            .onAppear(perform: handleChatAppear)
            // The ID is taken while the chat exists. One that was just deleted closes too, and reading it then can crash.
            .onDisappear { [chatID = conversationEntity.id] in
                AudioClipPlayer.shared.stop(ifFromChat: chatID)
                handleChatDisappear()
            }
            .onChange(of: conversationEntity.id) { previousID, _ in
                AudioClipPlayer.shared.stop(ifFromChat: previousID)
                handleConversationSwitch()
            }
            .background {
                ChatComposerTextChangeObserver(composerTextStore: editingUserMessageTextStore) { newValue in
                    updateSlashCommandState(for: newValue, target: .editMessage)
                }
            }
            // `conversationEntity.messages.count` and `.updatedAt` are observed
            // inside `ChatConversationChangeObserverView` (a 0-sized child view) so
            // streaming-token writes don't re-evaluate `ChatView.body`.
            .background {
                ChatConversationChangeObserverView(
                    conversation: conversationEntity,
                    onMessageCountChanged: handleObservedMessageCountChange,
                    onUpdatedAtChanged: handleObservedConversationUpdate
                )
            }
            .background {
                ChatContextUsageChangeObserverView(
                    store: composerControlsStore,
                    token: { _ in contextUsageRefreshToken },
                    onTokenChange: { refreshContextUsageEstimate() }
                )
            }
            .onChange(of: extensionCredentialStore.status) { previous, current in
                handleExtensionCredentialStatusSideEffects(previous: previous, current: current)
            }
            .focusedSceneValue(\.chatActions, chatFocusedActions)
    }

    func handleChatDisappear() {
        renderCache.cancelPendingWork()
        contextUsageRefreshTask?.cancel()
        contextUsageRefreshTask = nil
        draftContextUsageRefreshTask?.cancel()
        draftContextUsageRefreshTask = nil
        flushPendingPersistenceSave()
    }

    func handleObservedMessageCountChange() {
        guard !defersObservedMessageCacheRebuild else { return }
        rebuildMessageCachesIfNeeded()
    }

    func handleObservedConversationUpdate() {
        guard !defersObservedMessageCacheRebuild else { return }
        scheduleUpdatedAtDrivenCacheRebuild()
    }

    func scheduleUpdatedAtDrivenCacheRebuild() {
        // Debounce updatedAt-driven cache rebuilds so that rapid successive
        // updates (e.g. tool-call loops persisting messages back-to-back) are
        // coalesced into a single rebuild.
        renderCache.scheduleDebouncedRebuild(after: .milliseconds(150)) {
            rebuildMessageCachesIfNeeded()
        }
    }
}
