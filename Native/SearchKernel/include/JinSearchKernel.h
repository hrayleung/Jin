#ifndef JIN_SEARCH_KERNEL_H
#define JIN_SEARCH_KERNEL_H

#include <stddef.h>
#include <stdint.h>

// The inner loops of chat search, in C because they run over every chat on every keystroke.
// They work on UTF-8 bytes, keep no state, allocate nothing and never read outside the buffers they are given.

/// How far comparing bytes finds exactly what Foundation's case-insensitive search finds.
/// `ConversationSearchParityTests` checks every character of both plain kinds against Foundation.
typedef enum __attribute__((enum_extensibility(closed))) {
    /// Characters that only ever match themselves, or the other case of an ASCII letter.
    JinTextKindPlain = 0,
    /// Plain while the query has no digit. After a digit Foundation compares loosely: "1" finds "①", "1e" finds "1é".
    JinTextKindPlainWithoutDigits = 1,
    /// Everything else: combining marks, ligatures, variation selectors, unassigned characters, broken UTF-8.
    JinTextKindNeedsFoundation = 2,
} JinTextKind;

/// The offset of the first `needle` in `text`, or -1. ASCII letters match in either case, other bytes exactly.
/// Capital ASCII letters in `needle` must already be lowercased.
ptrdiff_t jin_search_find(const uint8_t *text, size_t text_length, const uint8_t *needle, size_t needle_length);

/// The strictest kind among the characters of `text`.
JinTextKind jin_search_classify(const uint8_t *text, size_t length);

/// Collects what a stored message says: the text, quotes and file names of a JSON-encoded `[ContentPart]`, joined by
/// spaces. Images and other payloads are stepped over, not decoded.
///
/// Returns the length of the result. When that exceeds `capacity`, `output` is incomplete: call again with more room.
/// Returns -1 for JSON that `JSONEncoder` would not have written for `[ContentPart]`.
ptrdiff_t jin_search_extract(const uint8_t *json, size_t json_length, uint8_t *output, size_t capacity);

#endif
