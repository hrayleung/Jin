# Jin

Native macOS LLM client: SwiftUI + SwiftData, Swift Package Manager. App code is in `Sources/`, the C inner loops of chat search are in `Native/`, XCTest suites are in `Tests/JinTests/`.

- Build `swift build` · test `swift test` (one suite: `swift test --filter <Suite>`) · run `swift run Jin`.
- Conventions are enforced by tests, not prose: `RepositoryConventionsTests`, `ProviderRegistrationCompletenessTests`, `ModelCatalogIntegrityTests`, `AppcastIntegrityTests`, `AgentInstructionReferencesTests`. Keep `swift test` green.
- After a code change, run `bash Packaging/package.sh` once. Skip it for docs-only changes.
- Pull requests must not include screenshots that show real conversation content.
- If the user is angry or upset about your work, spawn a team of Opus agents to investigate the problem in depth.

## Review guidelines

Codex reviews every PR automatically; Claude reviews on request (`@claude /code-review:code-review`).

- Flag only real P0/P1 problems: correctness, Swift concurrency and actor isolation, SwiftData persistence or data loss, security. No style nits.
- Before flagging a provider parameter, check the official API docs for that exact model and endpoint.
- Don't suggest moving credentials to the Keychain, rendering markdown or the timeline in a WebView again, or swapping SwiftUI `Material` for `Color` on scroll or hover. All three are deliberate.
- Don't ask for packaging on docs-only changes.
