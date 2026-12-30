<p align="center">
  <img src="tmp/banner.png" alt="Jin Banner" />
</p>

# Jin

A native macOS app for working with multiple LLM providers from one conversation workspace.
Conversation-first, tool-aware, and built for macOS instead of Electron.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-000000?logo=apple&logoColor=white)
![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue)

<p align="center">
  <img src="docs/screenshots/code-exec.png" alt="Code execution with generated visualization in chat" width="1200" />
</p>

## Why Jin

- **Conversation-first** — Built around chat flow and fast iteration, not workspace clutter
- **Provider-aware controls** — Exposes model-specific settings like reasoning, search, caching, PDF handling, service tier, code execution, and media options instead of hiding them behind generic presets
- **Native macOS workflow** — SwiftUI app with drag-and-drop, split views, custom keyboard shortcuts, recovery tools, and Sparkle updates
- **One app for chat + tools** — Chat, MCP, built-in search, artifacts, voice, coding workflows, and media generation live in the same workspace

## Features

- **Multi-provider chat** — Work across OpenAI, Anthropic, Gemini, Vertex AI, xAI, gateway providers, and more from one app
- **Parallel multi-model chat** — Add up to 3 models to one conversation, compare responses side-by-side, and keep per-model context independent
- **Multimodal threads** — Mix text, images, files, audio, PDFs, and generated media in one conversation
- **Markdown, code, and LaTeX rendering** — Syntax-highlighted code blocks, markdown rendering, inline/block math, and copy-friendly output
- **Reasoning and advanced model controls** — Per-chat controls for reasoning budget, web search, prompt caching, PDF mode, OpenAI service tier, and other provider-specific options
- **Search and grounding** — Provider-native web search plus built-in search plugins, source cards, citation timeline, and Google Maps grounding for Gemini / Vertex AI
- **MCP tool calling** — Connect external tools and data through MCP servers over stdio or HTTP, with persistent or ephemeral server lifecycles
- **Provider-native code execution** — Run supported model-side code execution flows with visible activity timeline, logs, generated images, and downloadable files
- **Artifacts workspace** — Inline HTML, React, and ECharts artifacts with split-pane preview, version history, source export, and reusable artifact IDs
- **Image and video generation** — Image generation/editing across OpenAI (GPT Image / DALL·E) and xAI; video generation across xAI, Google Veo (Gemini & Vertex), and OpenRouter SeedDance, including source-image and source-URL edit workflows where available
- **Music, voices and 3D models** — The fal models of omp pass also make songs, sound effects, speech and 3D models, which you can play or turn around right in the chat
- **PDF and OCR handling** — Native PDF upload where supported, with Mistral OCR / MinerU / DeepSeek / OpenRouter / Firecrawl as cloud OCR fallbacks plus local macOS extraction
- **Voice workflows** — Speech-to-text and text-to-speech via cloud providers, with a floating mini-player for chat playback
- **Assistants and defaults** — Named assistants with custom prompts, language preference, model defaults, temperature/output settings, and optional history truncation
- **Quoted reply blocks** — Pin a snippet from any message into the composer as a structured quote so the next turn keeps the reference highlighted in the thread
- **macOS polish** — Configurable shortcuts, drag-and-drop attachments, storage breakdown with chat diagnostics, recovery pack export/import, and in-app Sparkle update controls

## Screenshots

<p align="center">
  <img src="docs/screenshots/multi-model-chat.png" alt="Parallel multi-model conversation in one chat with side-by-side responses" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/code-highlight.png" alt="Syntax-highlighted code blocks in a conversation" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/latex.png" alt="LaTeX math rendering in a conversation" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/chat-web-search.png" alt="Chat with in-thread web search and source timeline" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/tool-calling.png" alt="Tool calling flow with MCP tools in chat" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/artifact.png" alt="Interactive artifact with React component rendered in split workspace" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/image-generation.png" alt="Image generation result in a conversation" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/video-generation.png" alt="Video generation playback in chat" width="1200" />
</p>

<p align="center">
  <img src="docs/screenshots/provider-settings.png" alt="Provider and model settings panel" width="1200" />
</p>

## Supported Providers

Configure providers in **Settings > Providers**. Jin supports direct providers, gateways, and coding-focused runtimes:

OpenAI · OpenAI (WebSocket) · Anthropic · Claude Managed Agents · Gemini (AI Studio) · Vertex AI · xAI · Meta · Perplexity · Groq · Cohere · Mistral · DeepInfra · Together AI · Baseten · RunInfra · Modal · Makora · Fireworks · SambaNova · Databricks · Cerebras · DeepSeek · Zhipu Coding Plan · MiniMax · MiniMax Token Plan · Xiaomi MiMo Token Plan · Kimi for Coding · Zyphra · SubQ · MorphLLM · omp pass · OpenCode Go · GitHub Copilot · Ramp Router · OpenRouter · OpenAI Compatible · Cloudflare AI Gateway · Vercel AI Gateway

- **Most providers** use an API key.
- **Vertex AI** uses a service account JSON.
- **Claude Managed Agents** uses an Anthropic API key and routes through Anthropic's managed-agent runtime (custom tools, persistent sessions, prompt caching).
- **Meta** uses a Model API key against `https://api.meta.ai/v1` and ships Muse Spark 1.2 / 1.1 / 1.2 Contributor. Jin talks to Meta over the Responses API for multimodal input, tools, and web search grounding.
- **omp pass** (Oh My Pi / Stencil Cloud, `https://cloud.stencil.so/v1`) authenticates with a personal `sk-omp-…` API key from `https://pass.omp.sh` across every route (`Authorization: Bearer`) and sends each `<vendor>/<model>` ID over its native wire: `anthropic/*` on `/v1/messages`, `openai/*` on `/v1/responses` (including audio input on `openai/gpt-6.3-astra`), and every other chat model on `/v1/chat/completions`. Grok Imagine makes and edits images. The `fal/*` models make images, video, audio and 3D models: they run as media jobs billed to your pass, and the sliders button in the composer shows each model's own options. **Fetch Models** reads Cloud's live roster, context limits, and any `x-stencil-speed` (`fast` / `ultrafast`) tiers available on your plan, and lets you pick which `fal/*` models to add.
- **OpenCode Go** is a flat-fee subscription at `https://opencode.ai/zen/go/v1`. Jin routes each model to the documented endpoint, including Grok 4.6 and GPT-5.6 Luna over the Responses API (Grok 4.6: always-on low/medium/high/xhigh reasoning, vision, sampling), plus Muse Spark 1.2 and Muse Spark 1.2 Contributor over the Responses API (always-on reasoning with a visible effort control, vision, native PDF). Contributor-tier prompts may be used to train Meta models.
- **Ramp Router** is a gateway at `https://api.router.com/v1` fronting Anthropic, OpenAI, xAI, and Fireworks-hosted open models on one key. It is Responses-only — there is no Chat Completions endpoint — so Jin sends every model to `POST /v1/responses`. Model IDs are account-scoped and differ from the labels in Router's docs table (`claude-opus-5`, `accounts/fireworks/models/kimi-k3`), so use **Fetch Models**: Jin reads Router's per-model limits, input modalities, and reasoning bands straight off `/v1/models`. Web search is available on the OpenAI-served models; Router has no file-upload API, so PDFs are sent as extracted text.
- **Xiaomi MiMo Token Plan** ships in two flavors — Anthropic-compatible and OpenAI-compatible — so you can use whichever upstream API surface a given MiMo model expects.
- **Makora** is an OpenAI-compatible inference API at `https://inference.makora.com/v1`. Jin seeds the current makora.com lineup (Kimi K3, DeepSeek V4 Flash 0731, GLM 5.2 FP8/NVFP4, Gemma 4 26B A4B) and rewrites vLLM thinking parameters (`chat_template_kwargs`, `include_reasoning`) so reasoning actually turns on. Fetch Models pulls the live `/v1/models` catalog.
- **Modal** uses one provider and one proxy token (Token ID `wk-…` + Token Secret `ws-…`). Each model you deploy (`modal endpoint create --model …`) has its own URL — add those URLs with **Add Endpoint** or **Fetch from Provider**. Do not create a new Modal provider per model.
- **Gateway providers** such as OpenRouter, Cloudflare AI Gateway, Vercel AI Gateway, and OpenAI Compatible can route upstream models while still benefiting from Jin's model metadata when the exact upstream model ID is known.

### Model Catalog

- Jin ships with curated seed models for major providers so you can start chatting immediately after adding credentials.
- Use **Fetch Models** to pull fresh provider model lists when the provider supports catalog fetching.
- You can also add model IDs manually, including gateway-prefixed IDs like `openai/...` and `anthropic/...`.
- Known models use exact-ID capability metadata for context window, reasoning behavior, vision, web search, PDF handling, code execution, image/video generation, and other features.
- Unknown model IDs still work, but Jin falls back to conservative defaults until metadata is available.

## Plugins

All plugins are optional and configured in **Settings > Plugins**.

| Plugin | Services |
|--------|----------|
| Web Search | TinyFish, Exa, Brave Search, Jina Search, Firecrawl, Tavily, Perplexity Search |
| Text-to-Speech | OpenAI, OpenRouter, omp pass, Groq, Mistral, ElevenLabs, Xiaomi MiMo |
| Speech-to-Text | OpenAI, OpenRouter, omp pass, Groq, Mistral, ElevenLabs |
| PDF OCR | Mistral OCR, MinerU, DeepSeek (via DeepInfra), OpenRouter OCR, Firecrawl OCR — used as fallback when the active model can't natively ingest PDFs |
| Chat Naming | Automatic conversation naming with a selected model |
| Cloudflare R2 Upload | Upload local videos to R2 and use public URLs in video workflows |

## MCP (Model Context Protocol)

Connect MCP servers under **Settings > MCP Servers**.

- Supports **persistent** and **ephemeral** server lifecycles
- Supports **stdio** and **HTTP** transports, including streaming HTTP setups
- Supports server presets plus `mcpServers` JSON import
- Keeps per-server tool enablement and per-chat MCP selection separate
- Supports HTTP authentication with bearer token or custom headers

## Installation

### Download

Download the latest release from the [Releases](../../releases) page.

- Download `Jin-<version>.zip` or the DMG when available
- Jin uses [Sparkle](https://github.com/sparkle-project/Sparkle) for in-app updates after installation
- Current packaged builds are **Apple Silicon-only**
- If your release is zipped, unzip it first

### If macOS blocks the app

If macOS shows a warning like "is damaged and can't be opened" or "Apple could not verify":

1. Move `Jin.app` to `/Applications`.
2. Right-click `Jin.app` and choose **Open** once.
3. If it is still blocked, open **System Settings > Privacy & Security**.
4. Click **Open Anyway** for Jin, then confirm **Open**.
5. If needed, clear quarantine and retry:

```bash
xattr -dr com.apple.quarantine /Applications/Jin.app
```

### Requirements

- Apple Silicon Mac for packaged release builds
- macOS 14 (Sonoma) or later

## Getting Started

1. Launch Jin.
2. Open **Settings > Providers** and add a provider credential. Most providers use API keys, while Vertex AI uses a service account JSON.
3. Start a new conversation and pick one model, or add up to 3 models to the same chat.
4. Optional: enable plugins in **Settings > Plugins** for search, OCR, voice, or cloud upload.
5. Optional: add MCP servers in **Settings > MCP Servers** for tool calling.
6. Optional: customize **General** settings for appearance, keyboard shortcuts, chat defaults, updates, and data / recovery tools.

## Build from Source

```bash
git clone https://github.com/hrayleung/Jin.git
cd Jin
swift build
swift test
swift run Jin                 # Run from the command line (Debug)
open Package.swift           # Open in Xcode
bash Packaging/package.sh    # Build arm64 .app bundle and create dist/Jin.zip
bash Packaging/package.sh dmg
```

Requires Swift 5.9+ / Xcode 15+.

## Updates & Release

Jin uses [Sparkle](https://github.com/sparkle-project/Sparkle) for in-app updates.

- **Settings > General > Updates** exposes automatic update checks and optional pre-release channel opt-in
- Update feed and signing key are configured in `Packaging/Info.plist` (`SUFeedURL`, `SUPublicEDKey`)
- The appcast lives at `docs/appcast.xml`
- Run `Packaging/release.sh` on the release Mac to package Jin, sign the Sparkle update, and publish to GitHub. GitHub Actions runs the tests.

## Contributing

Contributions are welcome. Unless explicitly stated otherwise, contributions are accepted under the same [Apache License 2.0](LICENSE).

## License

[Apache License 2.0](LICENSE) — permissive open-source licensing with an express patent grant. See the [full license text](https://www.apache.org/licenses/LICENSE-2.0) for details.

## Acknowledgments

- [MCP Swift SDK](https://github.com/modelcontextprotocol/swift-sdk) — Model Context Protocol client library
- [Sparkle](https://github.com/sparkle-project/Sparkle) — In-app update framework for macOS
- [Alamofire](https://github.com/Alamofire/Alamofire) — Networking primitives
- [Kingfisher](https://github.com/onevcat/Kingfisher) — Image loading and caching
- [swift-collections](https://github.com/apple/swift-collections) — Ordered/persistent collection types
- [Lobe Icons](https://github.com/lobehub/lobe-icons) — Provider icon assets
