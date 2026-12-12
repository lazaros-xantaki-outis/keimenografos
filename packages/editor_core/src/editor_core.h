#ifndef KEIMENOGRAFOS_CORE_H
#define KEIMENOGRAFOS_CORE_H
#include <stddef.h>
#include <stdint.h>
#if defined(_WIN32)
#define EDITOR_API __declspec(dllexport)
#else
#define EDITOR_API __attribute__((visibility("default"))) __attribute__((used))
#endif
/* Returns 1 for valid UTF-8 plain text, 0 for invalid input. Counts Unicode
 * scalar values, whitespace-delimited words and logical lines (CRLF is one).
 * All outputs are set to zero on invalid input. Empty text has one line. */
EDITOR_API int editor_analyze(const uint8_t *text, size_t length,
                             uint32_t *characters, uint32_t *words, uint32_t *lines);
#endif
