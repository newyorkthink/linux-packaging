#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include <dlfcn.h>
#include <errno.h>
#include <limits.h>
#include <spawn.h>
#include <stdlib.h>
#include <string.h>

typedef void *(*dlopen_fn_t)(const char *, int);
typedef void *(*dlmopen_fn_t)(Lmid_t, const char *, int);
typedef int (*posix_spawn_fn_t)(pid_t *, const char *,
                                const posix_spawn_file_actions_t *,
                                const posix_spawnattr_t *, char *const [],
                                char *const []);

static const char *remap_from_env(const char *path, char *out, size_t out_size)
{
    const char *mapping;
    const char *cursor;

    if (!path || path[0] != '/')
        return path;

    mapping = getenv("PATH_MAPPING");
    if (!mapping || !*mapping)
        return path;

    cursor = mapping;
    while (*cursor) {
        const char *entry_end = cursor;
        const char *colon = NULL;
        size_t from_len;
        size_t to_len;
        size_t suffix_len;

        while (*entry_end && *entry_end != ',' && *entry_end != '\n') {
            if (!colon && *entry_end == ':')
                colon = entry_end;
            entry_end++;
        }

        if (colon && colon > cursor && entry_end > colon + 1) {
            from_len = (size_t)(colon - cursor);
            to_len = (size_t)(entry_end - (colon + 1));

            while (from_len > 1 && cursor[from_len - 1] == '/')
                from_len--;
            while (to_len > 1 && (colon + 1)[to_len - 1] == '/')
                to_len--;

            if (strncmp(path, cursor, from_len) == 0 &&
                (path[from_len] == '\0' || path[from_len] == '/')) {
                suffix_len = strlen(path + from_len);
                if (to_len + suffix_len < out_size) {
                    memcpy(out, colon + 1, to_len);
                    memcpy(out + to_len, path + from_len, suffix_len + 1);
                    return out;
                }
            }
        }

        cursor = *entry_end ? entry_end + 1 : entry_end;
    }

    return path;
}

__attribute__((visibility("default")))
void *dlopen(const char *filename, int flags)
{
    static dlopen_fn_t real_dlopen = NULL;
    dlopen_fn_t fn = __atomic_load_n(&real_dlopen, __ATOMIC_ACQUIRE);
    char mapped[PATH_MAX];
    const char *target;

    if (!fn) {
        fn = (dlopen_fn_t)dlsym(RTLD_NEXT, "dlopen");
        if (!fn)
            return NULL;
        __atomic_store_n(&real_dlopen, fn, __ATOMIC_RELEASE);
    }

    target = remap_from_env(filename, mapped, sizeof(mapped));
    return fn(target, flags);
}

__attribute__((visibility("default")))
void *dlmopen(Lmid_t lmid, const char *filename, int flags)
{
    static dlmopen_fn_t real_dlmopen = NULL;
    dlmopen_fn_t fn = __atomic_load_n(&real_dlmopen, __ATOMIC_ACQUIRE);
    char mapped[PATH_MAX];
    const char *target;

    if (!fn) {
        fn = (dlmopen_fn_t)dlsym(RTLD_NEXT, "dlmopen");
        if (!fn)
            return NULL;
        __atomic_store_n(&real_dlmopen, fn, __ATOMIC_RELEASE);
    }

    target = remap_from_env(filename, mapped, sizeof(mapped));
    return fn(lmid, target, flags);
}

__attribute__((visibility("default")))
int posix_spawn(pid_t *pid, const char *path,
                const posix_spawn_file_actions_t *file_actions,
                const posix_spawnattr_t *attrp,
                char *const argv[], char *const envp[])
{
    static posix_spawn_fn_t real_spawn = NULL;
    posix_spawn_fn_t fn = __atomic_load_n(&real_spawn, __ATOMIC_ACQUIRE);
    char mapped[PATH_MAX];
    const char *target;

    if (!fn) {
        fn = (posix_spawn_fn_t)dlsym(RTLD_NEXT, "posix_spawn");
        if (!fn)
            return ENOSYS;
        __atomic_store_n(&real_spawn, fn, __ATOMIC_RELEASE);
    }

    target = remap_from_env(path, mapped, sizeof(mapped));
    return fn(pid, target, file_actions, attrp, argv, envp);
}

__attribute__((visibility("default")))
int posix_spawnp(pid_t *pid, const char *file,
                 const posix_spawn_file_actions_t *file_actions,
                 const posix_spawnattr_t *attrp,
                 char *const argv[], char *const envp[])
{
    static posix_spawn_fn_t real_spawnp = NULL;
    posix_spawn_fn_t fn = __atomic_load_n(&real_spawnp, __ATOMIC_ACQUIRE);
    char mapped[PATH_MAX];
    const char *target;

    if (!fn) {
        fn = (posix_spawn_fn_t)dlsym(RTLD_NEXT, "posix_spawnp");
        if (!fn)
            return ENOSYS;
        __atomic_store_n(&real_spawnp, fn, __ATOMIC_RELEASE);
    }

    target = remap_from_env(file, mapped, sizeof(mapped));
    return fn(pid, target, file_actions, attrp, argv, envp);
}
