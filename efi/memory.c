/* SPDX-License-Identifier: BSD-2-Clause */
#include <stddef.h>
#include <stdint.h>

int memcmp(const void *left, const void *right, size_t count)
{
    const unsigned char *a = left, *b = right;
    for (size_t i = 0; i < count; i++)
        if (a[i] != b[i])
            return (int)a[i] - b[i];
    return 0;
}

void *memchr(const void *data, int byte, size_t count)
{
    const unsigned char *p = data;
    for (size_t i = 0; i < count; i++)
        if (p[i] == (unsigned char)byte)
            return (void *)(p + i);
    return NULL;
}

void *memmove(void *dest, const void *source, size_t count)
{
    unsigned char *d = dest;
    const unsigned char *s = source;
    if ((uintptr_t)d <= (uintptr_t)s) {
        for (size_t i = 0; i < count; i++)
            d[i] = s[i];
    } else {
        while (count) {
            count--;
            d[count] = s[count];
        }
    }
    return dest;
}

/* libfdt parses decimal offsets in overlay fixups. */
unsigned long strtoul(const char *text, char **end, int base)
{
    const char *digit = text;
    unsigned long value = 0;

    if (base == 10) {
        while (*digit >= '0' && *digit <= '9') {
            unsigned int next = *digit++ - '0';

            if (value > (~0UL - next) / 10)
                value = ~0UL;
            else
                value = value * 10 + next;
        }
    }
    *end = (char *)digit;
    return value;
}
