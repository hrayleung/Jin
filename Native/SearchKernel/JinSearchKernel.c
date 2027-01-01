#include "JinSearchKernel.h"

#include <stdbool.h>
#include <string.h>

#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif

// MARK: - Find

/// 0x20 for a lowercase ASCII letter, else 0. OR-ing it into a byte of the text makes the capital equal to the needle's
/// letter and cannot make any other byte equal to it.
static inline uint8_t case_bit(uint8_t needle_byte) {
    return (uint8_t)(needle_byte - 'a') < 26 ? 0x20 : 0;
}

static inline bool matches(const uint8_t *text, const uint8_t *needle, size_t length) {
    for (size_t i = 0; i < length; i++) {
        if ((text[i] | case_bit(needle[i])) != needle[i]) return false;
    }
    return true;
}

#if defined(__ARM_NEON)
/// The needle's first and last byte, spread over vectors. Few places in real text have both at the right distance.
typedef struct {
    uint8x16_t first, first_case, last, last_case;
    size_t last_offset;
} needle_ends;

/// 0xFF for each of the 16 positions from `text` where both ends of the needle fit.
static inline uint8x16_t candidates(const uint8_t *text, const needle_ends *ends) {
    uint8x16_t first = vceqq_u8(vorrq_u8(vld1q_u8(text), ends->first_case), ends->first);
    uint8x16_t last = vceqq_u8(vorrq_u8(vld1q_u8(text + ends->last_offset), ends->last_case), ends->last);
    return vandq_u8(first, last);
}

/// The first candidate that matches in full, or -1.
static inline ptrdiff_t first_match(
    uint8x16_t mask, const uint8_t *text, size_t start, const uint8_t *needle, size_t needle_length
) {
    // Narrowing leaves four bits per position, in order.
    uint64_t bits = vget_lane_u64(vreinterpret_u64_u8(vshrn_n_u16(vreinterpretq_u16_u8(mask), 4)), 0);
    while (bits != 0) {
        unsigned position = (unsigned)__builtin_ctzll(bits) >> 2;
        if (matches(text + start + position, needle, needle_length)) return (ptrdiff_t)(start + position);
        bits &= ~(0xFULL << (position * 4));
    }
    return -1;
}
#endif

ptrdiff_t jin_search_find(const uint8_t *text, size_t text_length, const uint8_t *needle, size_t needle_length) {
    if (needle_length == 0 || needle_length > text_length) return -1;
    const size_t last_start = text_length - needle_length;
    size_t start = 0;

#if defined(__ARM_NEON)
    const size_t last_offset = needle_length - 1;
    const needle_ends ends = {
        .first = vdupq_n_u8(needle[0]),
        .first_case = vdupq_n_u8(case_bit(needle[0])),
        .last = vdupq_n_u8(needle[last_offset]),
        .last_case = vdupq_n_u8(case_bit(needle[last_offset])),
        .last_offset = last_offset,
    };

    // A block may start at `start` while its last position is still a possible match, which also keeps both loads of
    // `candidates` inside the text.
    for (; start + 63 <= last_start; start += 64) {
        uint8x16_t masks[4];
        for (size_t i = 0; i < 4; i++) masks[i] = candidates(text + start + i * 16, &ends);
        uint8x16_t any = vorrq_u8(vorrq_u8(masks[0], masks[1]), vorrq_u8(masks[2], masks[3]));
        if (vmaxvq_u32(vreinterpretq_u32_u8(any)) == 0) continue;
        for (size_t i = 0; i < 4; i++) {
            ptrdiff_t found = first_match(masks[i], text, start + i * 16, needle, needle_length);
            if (found >= 0) return found;
        }
    }
    for (; start + 15 <= last_start; start += 16) {
        ptrdiff_t found = first_match(candidates(text + start, &ends), text, start, needle, needle_length);
        if (found >= 0) return found;
    }
#endif

    for (; start <= last_start; start++) {
        if (matches(text + start, needle, needle_length)) return (ptrdiff_t)start;
    }
    return -1;
}

// MARK: - Classify

typedef struct {
    uint32_t first, last;
    JinTextKind kind;
} character_range;

#define P JinTextKindPlain
#define D JinTextKindPlainWithoutDigits

/// Every character byte comparison is trusted with, in order. Anything missing needs Foundation, so leaving a character
/// out costs speed and never accuracy.
static const character_range known_characters[] = {
    // ASCII, minus control characters
    {0x0009, 0x000A, P}, {0x000D, 0x000D, P}, {0x0020, 0x007E, P},
    // Latin-1 symbols; ª º ² ³ ¹ ¼ ½ ¾ are variants of letters and digits. No soft hyphen.
    {0x00A0, 0x00A9, P}, {0x00AA, 0x00AA, D}, {0x00AB, 0x00AC, P}, {0x00AE, 0x00B1, P}, {0x00B2, 0x00B3, D},
    {0x00B4, 0x00B4, P}, {0x00B5, 0x00B5, D}, {0x00B6, 0x00B8, P}, {0x00B9, 0x00BA, D}, {0x00BB, 0x00BB, P},
    {0x00BC, 0x00BE, D}, {0x00BF, 0x00BF, P},
    // Accented Latin, Greek, Cyrillic and Vietnamese letters. Left out are those that fold to other letters: ß İ ı ŉ ſ ΐ ΰ.
    {0x00C0, 0x00D6, D}, {0x00D7, 0x00D7, P}, {0x00D8, 0x00DE, D}, {0x00E0, 0x00F6, D}, {0x00F7, 0x00F7, P},
    {0x00F8, 0x012F, D}, {0x0132, 0x0148, D}, {0x014A, 0x017E, D}, {0x0386, 0x0386, D}, {0x0388, 0x038A, D},
    {0x038C, 0x038C, D}, {0x038E, 0x038F, D}, {0x0391, 0x03A1, D}, {0x03A3, 0x03AF, D}, {0x03B1, 0x03CE, D},
    {0x0400, 0x0481, D}, {0x048A, 0x052F, D}, {0x1EA0, 0x1EF9, D},
    // Spaces, dashes, quotes, superscripts, currency. No zero-width characters.
    {0x2002, 0x200A, D}, {0x2010, 0x2027, P}, {0x202F, 0x205E, P}, {0x2070, 0x2071, D}, {0x2074, 0x208E, D},
    {0x2090, 0x209C, D}, {0x20A0, 0x20A7, P}, {0x20A8, 0x20A8, D}, {0x20A9, 0x20C0, P},
    // Letterlike symbols, fractions and Roman numerals. No Kelvin sign, which is a K.
    {0x2100, 0x2129, D}, {0x212B, 0x218B, D},
    // Arrows, mathematics, technical symbols, box drawing, dingbats. ① and its relatives are variants of digits.
    {0x2190, 0x2328, P}, {0x232B, 0x23FF, P}, {0x2460, 0x24FF, D}, {0x2500, 0x2775, P}, {0x2776, 0x2793, D},
    {0x2794, 0x2ADB, P}, {0x2ADD, 0x2BFF, P},
    // CJK punctuation, kana, bopomofo, Hangul letters, enclosed CJK. No voicing or tone marks.
    {0x3000, 0x3006, P}, {0x3007, 0x3007, D}, {0x3008, 0x3020, P}, {0x3021, 0x3029, D}, {0x3030, 0x3037, P},
    {0x3038, 0x303A, D}, {0x303B, 0x303F, P}, {0x3041, 0x3096, P}, {0x309B, 0x30FF, P}, {0x3105, 0x312F, P},
    {0x3131, 0x318E, P}, {0x3190, 0x319F, D}, {0x31C0, 0x31E3, P}, {0x31F0, 0x31FF, P}, {0x3200, 0x321E, D},
    {0x3220, 0x33FF, D},
    // Han and Hangul syllables
    {0x3400, 0x9FFF, P}, {0xAC00, 0xD7A3, P},
    // Full-width punctuation and half-width katakana. No full-width letters, no half-width voicing marks.
    {0xFF01, 0xFF0F, P}, {0xFF10, 0xFF19, D}, {0xFF1A, 0xFF20, P}, {0xFF3B, 0xFF40, P}, {0xFF5B, 0xFF9D, P},
    {0xFFE0, 0xFFE6, P},
    // Emoji. No skin tones, which change the emoji before them, and no flags.
    {0x1F300, 0x1F3FA, P}, {0x1F400, 0x1F64F, P}, {0x1F680, 0x1F6FF, P}, {0x1F780, 0x1F7FF, P}, {0x1F900, 0x1F9FF, P},
    {0x1FA70, 0x1FAFF, P},
    // Han extensions
    {0x20000, 0x2EBEF, P}, {0x30000, 0x323AF, P},
};

#undef P
#undef D

static JinTextKind kind_of(uint32_t character) {
    size_t low = 0, high = sizeof(known_characters) / sizeof(known_characters[0]);
    while (low < high) {
        size_t middle = low + (high - low) / 2;
        if (character > known_characters[middle].last) {
            low = middle + 1;
        } else if (character < known_characters[middle].first) {
            high = middle;
        } else {
            return known_characters[middle].kind;
        }
    }
    return JinTextKindNeedsFoundation;
}

static inline bool is_continuation(uint8_t byte) {
    return (byte & 0xC0) == 0x80;
}

/// Decodes the multi-byte character at `text`. Returns its length, or 0 when it is not valid UTF-8.
static size_t decode(const uint8_t *text, size_t available, uint32_t *character) {
    const uint8_t lead = text[0];
    if (lead >= 0xC2 && lead <= 0xDF && available >= 2 && is_continuation(text[1])) {
        *character = (uint32_t)(lead & 0x1F) << 6 | (text[1] & 0x3F);
        return 2;
    }
    if ((lead & 0xF0) == 0xE0 && available >= 3 && is_continuation(text[1]) && is_continuation(text[2])) {
        *character = (uint32_t)(lead & 0x0F) << 12 | (uint32_t)(text[1] & 0x3F) << 6 | (text[2] & 0x3F);
        const bool surrogate = *character >= 0xD800 && *character <= 0xDFFF;
        return *character >= 0x800 && !surrogate ? 3 : 0;
    }
    if (lead >= 0xF0 && lead <= 0xF4 && available >= 4
        && is_continuation(text[1]) && is_continuation(text[2]) && is_continuation(text[3])) {
        *character = (uint32_t)(lead & 0x07) << 18 | (uint32_t)(text[1] & 0x3F) << 12
            | (uint32_t)(text[2] & 0x3F) << 6 | (text[3] & 0x3F);
        return *character >= 0x10000 && *character <= 0x10FFFF ? 4 : 0;
    }
    return 0;
}

static inline bool is_plain_ascii(uint8_t byte) {
    return (byte >= 0x20 && byte <= 0x7E) || byte == '\n' || byte == '\t' || byte == '\r';
}

JinTextKind jin_search_classify(const uint8_t *text, size_t length) {
    JinTextKind strictest = JinTextKindPlain;
    size_t at = 0;
    while (at < length) {
#if defined(__ARM_NEON)
        if (length - at >= 16) {
            const uint8x16_t block = vld1q_u8(text + at);
            const uint8x16_t printable = vcltq_u8(vsubq_u8(block, vdupq_n_u8(0x20)), vdupq_n_u8(0x5F));
            const uint8x16_t breaks = vorrq_u8(
                vceqq_u8(block, vdupq_n_u8('\n')),
                vorrq_u8(vceqq_u8(block, vdupq_n_u8('\t')), vceqq_u8(block, vdupq_n_u8('\r')))
            );
            if (vminvq_u8(vorrq_u8(printable, breaks)) == 0xFF) {
                at += 16;
                continue;
            }
        }
#endif
        const uint8_t byte = text[at];
        if (byte < 0x80) {
            if (!is_plain_ascii(byte)) return JinTextKindNeedsFoundation;
            at++;
            continue;
        }

        uint32_t character = 0;
        const size_t size = decode(text + at, length - at, &character);
        if (size == 0) return JinTextKindNeedsFoundation;
        at += size;
        // Most Chinese text: U+4000...U+9FFF needs no lookup.
        if (character >= 0x4000 && character <= 0x9FFF) continue;
        const JinTextKind kind = kind_of(character);
        if (kind == JinTextKindNeedsFoundation) return kind;
        if (kind > strictest) strictest = kind;
    }
    return strictest;
}

// MARK: - Extract

typedef struct {
    const uint8_t *at;
    const uint8_t *end;
} json_cursor;

/// What stands between the quotes of a JSON string, escapes included.
typedef struct {
    const uint8_t *start;
    size_t length;
} json_string;

static inline void skip_space(json_cursor *json) {
    while (json->at < json->end
           && (*json->at == ' ' || *json->at == '\n' || *json->at == '\r' || *json->at == '\t')) {
        json->at++;
    }
}

/// Steps over `byte`, which must come next.
static bool take(json_cursor *json, uint8_t byte) {
    skip_space(json);
    if (json->at == json->end || *json->at != byte) return false;
    json->at++;
    return true;
}

/// Reads a string without looking at its contents, so a 30 MB image costs one `memchr`.
static bool read_string(json_cursor *json, json_string *string) {
    if (!take(json, '"')) return false;
    const uint8_t *start = json->at;
    const uint8_t *from = start;
    while (from < json->end) {
        const uint8_t *quote = memchr(from, '"', (size_t)(json->end - from));
        if (quote == NULL) return false;
        // Backslashes pair up. An odd one out escapes the quote.
        const uint8_t *slashes = quote;
        while (slashes > start && slashes[-1] == '\\') slashes--;
        if ((quote - slashes) % 2 == 0) {
            string->start = start;
            string->length = (size_t)(quote - start);
            json->at = quote + 1;
            return true;
        }
        from = quote + 1;
    }
    return false;
}

static inline bool is_literal(uint8_t byte) {
    return (byte >= '0' && byte <= '9') || (byte >= 'a' && byte <= 'z') || byte == 'E' || byte == '-' || byte == '+'
        || byte == '.';
}

/// Steps over one value of any type.
static bool skip_value(json_cursor *json) {
    size_t depth = 0;
    do {
        skip_space(json);
        if (json->at == json->end) return false;
        const uint8_t byte = *json->at;
        if (byte == '"') {
            json_string ignored;
            if (!read_string(json, &ignored)) return false;
        } else if (byte == '{' || byte == '[') {
            depth++;
            json->at++;
        } else if (depth > 0 && (byte == '}' || byte == ']')) {
            depth--;
            json->at++;
        } else if (depth > 0 && (byte == ',' || byte == ':')) {
            json->at++;
        } else if (is_literal(byte)) {
            while (json->at < json->end && is_literal(*json->at)) json->at++;
        } else {
            return false;
        }
    } while (depth > 0);
    return true;
}

typedef enum { ITEM, END, MALFORMED } json_step;

/// Moves to the next item of the array or object whose opening bracket was just read.
static json_step next_item(json_cursor *json, uint8_t closing, bool *is_first) {
    if (take(json, closing)) return END;
    if (!*is_first && !take(json, ',')) return MALFORMED;
    *is_first = false;
    skip_space(json);
    return json->at < json->end ? ITEM : MALFORMED;
}

static inline bool equals(json_string string, const char *expected) {
    return string.length == strlen(expected) && memcmp(string.start, expected, string.length) == 0;
}

/// Reads an object and keeps the string it has under `wanted`.
static bool read_member(json_cursor *json, const char *wanted, json_string *value) {
    if (!take(json, '{')) return false;
    bool is_first = true;
    for (;;) {
        const json_step step = next_item(json, '}', &is_first);
        if (step == END) return true;
        json_string key;
        if (step == MALFORMED || !read_string(json, &key) || !take(json, ':')) return false;
        if (!(equals(key, wanted) ? read_string(json, value) : skip_value(json))) return false;
    }
}

typedef struct {
    uint8_t *bytes;
    size_t capacity;
    /// Keeps counting past `capacity`, so the caller learns how much room it takes.
    size_t length;
} text_output;

static void append(text_output *output, const uint8_t *bytes, size_t count) {
    if (count == 0) return;
    if (output->length <= output->capacity && count <= output->capacity - output->length) {
        memcpy(output->bytes + output->length, bytes, count);
    }
    output->length += count;
}

static inline void append_byte(text_output *output, uint8_t byte) {
    append(output, &byte, 1);
}

static bool read_hex(json_cursor *escape, uint32_t *unit) {
    if (escape->end - escape->at < 4) return false;
    *unit = 0;
    for (int i = 0; i < 4; i++) {
        const uint8_t digit = *escape->at++;
        uint32_t value;
        if (digit >= '0' && digit <= '9') {
            value = digit - '0';
        } else if ((digit | 0x20) >= 'a' && (digit | 0x20) <= 'f') {
            value = (digit | 0x20) - 'a' + 10;
        } else {
            return false;
        }
        *unit = *unit << 4 | value;
    }
    return true;
}

/// Appends the character of a `\u` escape, which takes two escapes beyond U+FFFF.
static bool append_unicode_escape(text_output *output, json_cursor *escape) {
    uint32_t character;
    if (!read_hex(escape, &character)) return false;
    if (character >= 0xDC00 && character <= 0xDFFF) return false;
    if (character >= 0xD800 && character <= 0xDBFF) {
        uint32_t low;
        if (escape->end - escape->at < 2 || escape->at[0] != '\\' || escape->at[1] != 'u') return false;
        escape->at += 2;
        if (!read_hex(escape, &low) || low < 0xDC00 || low > 0xDFFF) return false;
        character = 0x10000 + ((character - 0xD800) << 10) + (low - 0xDC00);
    }

    uint8_t bytes[4];
    size_t count;
    if (character < 0x80) {
        bytes[0] = (uint8_t)character;
        count = 1;
    } else if (character < 0x800) {
        bytes[0] = (uint8_t)(0xC0 | character >> 6);
        bytes[1] = (uint8_t)(0x80 | (character & 0x3F));
        count = 2;
    } else if (character < 0x10000) {
        bytes[0] = (uint8_t)(0xE0 | character >> 12);
        bytes[1] = (uint8_t)(0x80 | (character >> 6 & 0x3F));
        bytes[2] = (uint8_t)(0x80 | (character & 0x3F));
        count = 3;
    } else {
        bytes[0] = (uint8_t)(0xF0 | character >> 18);
        bytes[1] = (uint8_t)(0x80 | (character >> 12 & 0x3F));
        bytes[2] = (uint8_t)(0x80 | (character >> 6 & 0x3F));
        bytes[3] = (uint8_t)(0x80 | (character & 0x3F));
        count = 4;
    }
    append(output, bytes, count);
    return true;
}

static bool append_unescaped(text_output *output, json_string string) {
    json_cursor text = {string.start, string.start + string.length};
    while (text.at < text.end) {
        const uint8_t *slash = memchr(text.at, '\\', (size_t)(text.end - text.at));
        const uint8_t *stop = slash != NULL ? slash : text.end;
        append(output, text.at, (size_t)(stop - text.at));
        if (slash == NULL) return true;
        text.at = slash + 1;
        if (text.at == text.end) return false;
        switch (*text.at++) {
        case '"': append_byte(output, '"'); break;
        case '\\': append_byte(output, '\\'); break;
        case '/': append_byte(output, '/'); break;
        case 'b': append_byte(output, '\b'); break;
        case 'f': append_byte(output, '\f'); break;
        case 'n': append_byte(output, '\n'); break;
        case 'r': append_byte(output, '\r'); break;
        case 't': append_byte(output, '\t'); break;
        case 'u':
            if (!append_unicode_escape(output, &text)) return false;
            break;
        default: return false;
        }
    }
    return true;
}

ptrdiff_t jin_search_extract(const uint8_t *json_bytes, size_t json_length, uint8_t *bytes, size_t capacity) {
    if (json_length == 0) return -1;
    json_cursor json = {json_bytes, json_bytes + json_length};
    text_output output = {bytes, capacity, 0};
    bool has_output = false;

    if (!take(&json, '[')) return -1;
    bool is_first_part = true;
    for (;;) {
        const json_step part = next_item(&json, ']', &is_first_part);
        if (part == END) break;
        if (part == MALFORMED || !take(&json, '{')) return -1;

        // The keys come in any order, so what the part says is settled at its end.
        json_string type = {0}, text = {0}, quote = {0}, file_name = {0};
        bool is_first_member = true;
        for (;;) {
            const json_step member = next_item(&json, '}', &is_first_member);
            if (member == END) break;
            json_string key;
            if (member == MALFORMED || !read_string(&json, &key) || !take(&json, ':')) return -1;
            bool is_read;
            if (equals(key, "type")) {
                is_read = read_string(&json, &type);
            } else if (equals(key, "text")) {
                is_read = read_string(&json, &text);
            } else if (equals(key, "quote")) {
                is_read = read_member(&json, "quotedText", &quote);
            } else if (equals(key, "file")) {
                is_read = read_member(&json, "filename", &file_name);
            } else {
                is_read = skip_value(&json);
            }
            if (!is_read) return -1;
        }
        if (type.start == NULL) return -1;

        json_string said = {0};
        if (equals(type, "text")) {
            said = text;
        } else if (equals(type, "quote")) {
            said = quote;
        } else if (equals(type, "file")) {
            said = file_name;
        } else {
            continue;
        }
        if (said.start == NULL) return -1;
        if (has_output) append_byte(&output, ' ');
        has_output = true;
        if (!append_unescaped(&output, said)) return -1;
    }

    skip_space(&json);
    return json.at == json.end ? (ptrdiff_t)output.length : -1;
}
