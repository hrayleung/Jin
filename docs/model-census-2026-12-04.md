# Model Census: November 28 – December 4, 2026

Exhaustive 37-provider official-source census executed on 2026-12-04 under `.agents/skills/new-models-support/SKILL.md` (excluding the generic `.openaiCompatible` catch-all).

## Summary

- **Callable additions shipped**: 30 exact model IDs across 9 providers (`minimax`, `minimaxCodingPlan`, `openrouter`, `vercelAIGateway`, `opencodeGo`, `baseten`, `modal`, `together`, `morphllm`) plus Zhipu `glm-5.4` wire-level reasoning support.
- **No-new / already-cataloged**: 26 providers had no uncataloged callable releases in the window.
- **Blocked-adapter / non-chat surfaces**: Gemini Live API (`gemini-4-live`, `gemini-4-live-translate`), DeepInfra image/video-gen additions (`Lightricks/LTX-Compositing`, `ByteDance/Seedream-5.5`, `Qwen/Qwen-Image-3.0-Pro`), Vercel non-chat audio/transcription/eval routes (`microsoft/mai-transcribe-2.5`, `fish-audio/s3-pro`, `fish-audio/transcribe-2-pro`, `scaledown/extract-1`, `subquadratic/subq-snap-1.2`), Morph non-chat routes (`reflex`, `morph-transcribe`, `morph-transcribe-live`), and OpenCode Go embeddings/decision routes.
- **Auth-gated live inventory**: Ramp Router (`docs.router.com/supported-models` is display-only; `glm-5p4` requires live `GET /v1/models` verification with a Router key before cataloging).

## 37-Provider Official Census

| Provider | Official Models / Inventory URL | Changelog / Release Notes URL | Window Findings (Exact IDs) | Status |
| --- | --- | --- | --- | --- |
| OpenAI | https://developers.openai.com/api/docs/models.md | https://developers.openai.com/api/docs/changelog.md | No new callable models since Nov 28 | no-new |
| OpenAI (WebSocket) | https://developers.openai.com/api/docs/models.md | https://developers.openai.com/api/docs/changelog.md | Shares OpenAI Responses model set; no new releases | no-new |
| GitHub Copilot | https://docs.github.com/en/copilot/reference/ai-models/supported-models | https://models.github.ai/catalog/models | No new chat models in window | no-new |
| Groq | https://console.groq.com/docs/models | https://console.groq.com/docs/changelog | No new models in window | no-new |
| OpenRouter | https://openrouter.ai/api/v1/models | https://openrouter.ai/api/v1/images/models | `minimax/minimax-m4`, `z-ai/glm-5.4`, `amazon/ergo-1.0`, `stepfun/step-5`, `recursive/flint-v1.1:free`, `~recursive/flint-latest:free`, `scaledown/toolcall:free`, `~google/gemini-hydrogen-latest`, `~google/gemini-carbon-latest`, `~google/gemini-neon-latest`, `~moonshotai/kimi-pro-latest`, `recraft/recraft-v2`, `black-forest-labs/flux-3-1-image` | added |
| Cloudflare AI Gateway | https://developers.cloudflare.com/ai/models/ | https://developers.cloudflare.com/changelog/product/ai-gateway/ | No new Workers AI / Gateway chat models in window | no-new |
| Vercel AI Gateway | https://ai-gateway.vercel.sh/v1/models | https://vercel.com/changelog | Chat: `minimax/minimax-m4`, `zai/glm-5.4`, `amazon/ergo-1.0`, `stepfun/step-5`, `recursive/flint-v1.1`, `subquadratic/subq-savant-1.4`, `scaledown/toolcall`. Non-chat audio/transcribe/extract/snap routes blocked-adapter | added |
| Anthropic | https://platform.claude.com/docs/en/about-claude/models/overview | https://platform.claude.com/docs/en/release-notes/overview | No new Claude models in window | no-new |
| Claude Managed Agents | https://platform.claude.com/docs/en/managed-agents/agent-setup | https://platform.claude.com/docs/en/release-notes/overview | Shares Anthropic model set; no new releases | no-new |
| Cohere | https://docs.cohere.com/docs/models | https://docs.cohere.com/v2/changelog | No new models in window | no-new |
| Mistral | https://docs.mistral.ai/models | https://docs.mistral.ai/resources/changelogs | No new models in window | no-new |
| Perplexity | https://docs.perplexity.ai/docs/agent-api/models | https://docs.perplexity.ai/docs/resources/changelog | No new models in window | no-new |
| DeepInfra | https://api.deepinfra.com/models/list | https://deepinfra.com/models | Non-chat media models only (`Lightricks/LTX-Compositing`, `ByteDance/Seedream-5.5`, `Qwen/Qwen-Image-3.0-Pro`); Nov 20–26 chat additions already cataloged | blocked-adapter |
| Together AI | https://docs.together.ai/docs/serverless/models | https://docs.together.ai/docs/changelog | `stepfun-ai/Step-5` (Dec 2 serverless) | added |
| Baseten | https://docs.baseten.co/inference/model-apis/overview.md | https://www.baseten.co/resources/changelog/glm-54-available-on-baseten/ | `zai-org/GLM-5.4` (Dec 1) | added |
| RunInfra | https://runinfra.ai/inference-api | https://runinfra.ai/docs/changelog.md | No new models in window | no-new |
| xAI | https://docs.x.ai/developers/models | https://docs.x.ai/developers/release-notes | No new models in window | no-new |
| DeepSeek | https://api-docs.deepseek.com/quick_start/pricing/ | https://api-docs.deepseek.com/updates/ | No new models in window | no-new |
| Zhipu Coding Plan | https://docs.z.ai/devpack/overview | https://docs.z.ai/release-notes/new-released | `glm-5.4` already cataloged Nov 28; added wire-level `reasoning_effort` mapping in `OpenAICompatibleReasoningSupport` | already-cataloged |
| MiniMax | https://platform.minimax.io/docs/api-reference/api-overview | https://platform.minimax.io/docs/release-notes/models | `MiniMax-M4` (Dec 3) | added |
| MiniMax Token Plan | https://platform.minimax.io/docs/m-plan/intro | https://platform.minimax.io/docs/release-notes/models | `MiniMax-M4` (Dec 3) | added |
| Xiaomi MiMo Token Plan (OpenAI) | https://mimo.mi.com/static/docs/api/chat/openai-api-post.md | https://mimo.mi.com/static/docs/updates/model.md | No new models in window | no-new |
| Xiaomi MiMo Token Plan (Anthropic) | https://mimo.mi.com/static/docs/api/chat/anthropic-api-post.md | https://mimo.mi.com/static/docs/updates/model.md | No new models in window | no-new |
| Kimi for Coding | https://www.kimi.com/code/docs/en/kimi-code/models.html | https://www.kimi.com/code/docs/en/kimi-code/whats-new.html | No new models in window | no-new |
| Fireworks | https://fireworks.ai/models | https://docs.fireworks.ai/updates/changelog | Spot serverless tier for existing models; no new uncataloged model IDs | already-cataloged |
| Cerebras | https://inference-docs.cerebras.ai/models/overview | https://inference-docs.cerebras.ai/support/change-log | No new models in window | no-new |
| SambaNova | https://docs.sambanova.ai/docs/en/models/sambacloud-models | https://docs.sambanova.ai/docs/en/release-notes/sambacloud | No new models in window | no-new |
| Databricks | https://docs.databricks.com/aws/en/machine-learning/foundation-model-apis/supported-models.md | https://docs.databricks.com/aws/en/release-notes/unity-gateway | No new uncataloged models since Nov 28 | no-new |
| Modal | https://modal.com/docs/guide/supported-models | https://modal.com/library/zai/glm-5-4.md | `zai-org/GLM-5.4` | added |
| Makora | https://status.makora.com/ | https://status.makora.com/ | No new models in window | no-new |
| MorphLLM | https://www.morphllm.com/api/models/json?prices=list | https://www.morphllm.com/blog/amazon-ergo-abliterated | Chat: `morph-ergo-abliterated`, `morph-ergo`. Non-chat `reflex`, `morph-transcribe`, `morph-transcribe-live` and prior blocked `morph-dsv41flash-abliterated` stay blocked-adapter | added |
| OpenCode Go | https://opencode.ai/inference/go/v1/models | https://opencode.ai/console/changelog | `minimax-m4`, `glm-5.4`, `beam-contributor`, `step-5`, `hy4-flash` | added |
| Ramp Router | https://docs.router.com/supported-models | https://router.com/models | Display table lists `glm-5p4`, but Router requires live authenticated `GET /v1/models` to verify callable IDs and effort bands | blocked |
| Gemini (AI Studio) | https://ai.google.dev/gemini-api/docs/models | https://ai.google.dev/gemini-api/docs/changelog | `gemini-4-live`, `gemini-4-live-translate` (Dec 2, Gemini Live WebSocket API — not `generateContent`) | blocked-adapter |
| Vertex AI | https://docs.cloud.google.com/vertex-ai/generative-ai/docs/learn/models | https://docs.cloud.google.com/vertex-ai/docs/release-notes | No new `generateContent` chat models in window | no-new |
| Zyphra | https://api.zyphracloud.com/api/v1/models | https://www.zyphra.com/models | No new models in window | no-new |
| Meta | https://dev.meta.ai/docs/models | https://dev.meta.ai/docs/muse-code/changelog | No new models in window | no-new |

## Gateway Cross-Check

- **MiniMax M4**: native `MiniMax-M4` (MiniMax + MiniMax Token Plan), `minimax/minimax-m4` (OpenRouter + Vercel AI Gateway), `minimax-m4` (OpenCode Go).
- **GLM-5.4**: native `glm-5.4` (Zhipu Coding Plan — cataloged Nov 28, wire reasoning synced Dec 4), `z-ai/glm-5.4` (OpenRouter), `zai/glm-5.4` (Vercel AI Gateway), `zai-org/GLM-5.4` (Baseten + Modal), `glm-5.4` (OpenCode Go).
- **Step 5**: `stepfun-ai/Step-5` (Together AI), `stepfun/step-5` (OpenRouter + Vercel AI Gateway), `step-5` (OpenCode Go).
- **Amazon Ergo 1.0**: `amazon/ergo-1.0` (OpenRouter + Vercel AI Gateway), `morph-ergo` / `morph-ergo-abliterated` (MorphLLM).
- **Flint v1.1**: `recursive/flint-v1.1:free` / `~recursive/flint-latest:free` (OpenRouter), `recursive/flint-v1.1` (Vercel AI Gateway).

## Notes

- `.videoInput` is deliberately withheld on all new records until verified by a live synthetic clip probe, per repository policy (`CLAUDE.md`).
- Native `MiniMax-M4`, Together `stepfun-ai/Step-5`, and Modal `zai-org/GLM-5.4` leave `maxOutputTokens` unset (`nil`) because those providers do not publish a separate output token cap on their official model docs.
