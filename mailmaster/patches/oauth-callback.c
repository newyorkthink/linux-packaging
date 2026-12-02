#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct _cef_string_utf8_t {
    char *str;
    size_t length;
    void (*dtor)(char *str);
} cef_string_utf8_t;

extern int cef_string_utf16_to_utf8(const uint16_t *src, size_t src_len,
                                    cef_string_utf8_t *output);

static const char *find_bytes(const char *haystack, size_t haystack_len,
                              const char *needle, size_t needle_len)
{
    if (needle_len == 0 || haystack_len < needle_len) {
        return NULL;
    }
    for (size_t i = 0; i <= haystack_len - needle_len; ++i) {
        if (memcmp(haystack + i, needle, needle_len) == 0) {
            return haystack + i;
        }
    }
    return NULL;
}

/*
 * MailMaster 5.0.2.1011 的 OAuth 回调截获逻辑写死匹配 "http://localhost/?code="
 * 并从偏移 +23 处截取授权码。Google 按 RFC 9207 在查询串首位返回 iss=... 时，
 * 原逻辑会漏匹配并让 CEF 直连 localhost:80 报 ERR_CONNECTION_REFUSED。
 * 本函数仅在字符串为 http://localhost/?<前置参数>&code=<非空值>... 时，
 * 原地把 code=<值>& 调至查询串首位，总长度与缓冲区不变，其余字符串不做修改。
 */
int mailmaster_cef_string_utf16_to_utf8(const uint16_t *src, size_t src_len,
                                        cef_string_utf8_t *output)
{
    const int ret = cef_string_utf16_to_utf8(src, src_len, output);
    if (ret == 0 || output == NULL || output->str == NULL || output->dtor == NULL) {
        return ret;
    }

    static const char kLocalhostPrefix[] = "http://localhost/?";
    static const char kExpectedPrefix[] = "http://localhost/?code=";
    static const char kCodeParam[] = "&code=";
    const size_t kLocalhostLen = sizeof(kLocalhostPrefix) - 1;
    const size_t kExpectedLen = sizeof(kExpectedPrefix) - 1;
    const size_t kCodeParamLen = sizeof(kCodeParam) - 1;

    if (output->length <= kExpectedLen ||
        memcmp(output->str, kLocalhostPrefix, kLocalhostLen) != 0 ||
        memcmp(output->str, kExpectedPrefix, kExpectedLen) == 0) {
        return ret;
    }

    char *query = output->str + kLocalhostLen;
    size_t query_len = output->length - kLocalhostLen;
    const char *fragment = (const char *)memchr(query, '#', query_len);
    if (fragment != NULL) {
        query_len = (size_t)(fragment - query);
    }

    const char *amp_code = find_bytes(query, query_len, kCodeParam, kCodeParamLen);
    if (amp_code == NULL) {
        return ret;
    }

    const char *code_start = amp_code + 1;
    const size_t remaining = query_len - (size_t)(code_start - query);
    const char *next_amp = (const char *)memchr(code_start, '&', remaining);
    const char *code_end = (next_amp != NULL) ? next_amp : (query + query_len);
    const size_t code_len = (size_t)(code_end - code_start);
    if (code_len <= 5) {
        return ret;
    }

    const size_t prefix_len = (size_t)(amp_code - query);
    const size_t span_len = (size_t)(code_end - query);
    char *tmp = (char *)malloc(span_len);
    if (tmp == NULL) {
        return ret;
    }

    memcpy(tmp, code_start, code_len);
    tmp[code_len] = '&';
    memcpy(tmp + code_len + 1, query, prefix_len);
    memcpy(query, tmp, span_len);
    free(tmp);
    return ret;
}
