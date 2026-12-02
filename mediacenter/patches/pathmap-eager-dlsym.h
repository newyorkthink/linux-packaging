#ifndef JRIVER_PATHMAP_EAGER_DLSYM_H
#define JRIVER_PATHMAP_EAGER_DLSYM_H

#include <dlfcn.h>
#include <errno.h>
#include <stddef.h>
#include <string.h>

typedef struct {
    const char *name;
    void *ptr;
} pathmap_eager_entry_t;

static pathmap_eager_entry_t pathmap_eager_table[] = {
#include "pathmap-eager-symbols.h"
};

static int pathmap_eager_ready = 0;

__attribute__((constructor(101)))
static void pathmap_eager_init(void)
{
    int pm_saved_errno = errno;
    size_t pm_i;
    size_t pm_count = sizeof(pathmap_eager_table) / sizeof(pathmap_eager_table[0]);

    for (pm_i = 0; pm_i < pm_count; pm_i++) {
        pathmap_eager_table[pm_i].ptr = dlsym(RTLD_NEXT, pathmap_eager_table[pm_i].name);
    }
    (void)dlerror();
    errno = pm_saved_errno;
    __atomic_store_n(&pathmap_eager_ready, 1, __ATOMIC_RELEASE);
}

static __attribute__((noinline)) void *pathmap_eager_dlsym(void *pm_handle, const char *pm_symbol)
{
    if (pm_handle == RTLD_NEXT && pm_symbol &&
        __atomic_load_n(&pathmap_eager_ready, __ATOMIC_ACQUIRE)) {
        size_t pm_lo = 0;
        size_t pm_hi = sizeof(pathmap_eager_table) / sizeof(pathmap_eager_table[0]);

        while (pm_lo < pm_hi) {
            size_t pm_mid = pm_lo + (pm_hi - pm_lo) / 2;
            int pm_cmp = strcmp(pm_symbol, pathmap_eager_table[pm_mid].name);

            if (pm_cmp == 0)
                return pathmap_eager_table[pm_mid].ptr;
            if (pm_cmp < 0)
                pm_hi = pm_mid;
            else
                pm_lo = pm_mid + 1;
        }
    }
    return dlsym(pm_handle, pm_symbol);
}

#define dlsym(pm_handle, pm_symbol) pathmap_eager_dlsym((pm_handle), (pm_symbol))

#endif
