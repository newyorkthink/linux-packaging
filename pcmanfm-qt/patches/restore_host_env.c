#define _GNU_SOURCE

#include <dlfcn.h>
#include <errno.h>
#include <limits.h>
#include <spawn.h>
#include <stdarg.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

#define STACK_ENV_CAP 1024
#define STACK_ARGV_CAP 128

typedef int (*execve_fn_t)(const char *, char *const *, char *const *);
typedef int (*execvpe_fn_t)(const char *, char *const *, char *const *);
typedef int (*posix_spawn_fn_t)(pid_t *,
                                const char *,
                                const posix_spawn_file_actions_t *,
                                const posix_spawnattr_t *,
                                char *const *,
                                char *const *);

typedef struct {
    const char *name;
    size_t name_len;
    const char *saved_var;
    char *entry;
} managed_var_t;

static execve_fn_t real_execve = NULL;
static execvpe_fn_t real_execvpe = NULL;
static posix_spawn_fn_t real_posix_spawn = NULL;
static posix_spawn_fn_t real_posix_spawnp = NULL;

static int host_env_saved = 0;
static char saved_appdir_raw[PATH_MAX];
static char saved_appdir_real[PATH_MAX];
static char *saved_path = NULL;

static managed_var_t managed_vars[] = {
    {"LANG", 4, "PCMANFM_HOST_LANG", NULL},
    {"LANGUAGE", 8, "PCMANFM_HOST_LANGUAGE", NULL},
    {"LC_MESSAGES", 11, "PCMANFM_HOST_LC_MESSAGES", NULL},
    {"FONTCONFIG_FILE", 15, "PCMANFM_HOST_FONTCONFIG_FILE", NULL},
    {"QT_QPA_PLATFORMTHEME", 20, "PCMANFM_HOST_QT_QPA_PLATFORMTHEME", NULL},
    {"QT_STYLE_OVERRIDE", 17, "PCMANFM_HOST_QT_STYLE_OVERRIDE", NULL},
    {"XDG_DATA_DIRS", 13, "PCMANFM_HOST_XDG_DATA_DIRS", NULL},
    {"XDG_CONFIG_DIRS", 15, "PCMANFM_HOST_XDG_CONFIG_DIRS", NULL},
};

#define MANAGED_VAR_COUNT (sizeof(managed_vars) / sizeof(managed_vars[0]))

static void copy_trimmed_dir(char *dst, size_t dst_size, const char *src)
{
    size_t len;

    if (dst_size == 0)
        return;
    dst[0] = '\0';
    if (src == NULL || src[0] == '\0')
        return;

    len = strlen(src);
    while (len > 1 && src[len - 1] == '/')
        len--;
    if (len >= dst_size)
        return;

    memcpy(dst, src, len);
    dst[len] = '\0';
}

static char *make_env_entry(const char *name, size_t name_len, const char *val)
{
    size_t val_len = strlen(val);
    char *entry = malloc(name_len + 1 + val_len + 1);

    if (entry == NULL)
        return NULL;

    memcpy(entry, name, name_len);
    entry[name_len] = '=';
    memcpy(entry + name_len + 1, val, val_len + 1);
    return entry;
}

static void resolve_real_symbols(void)
{
    if (real_execve == NULL) {
        union {
            void *obj;
            execve_fn_t fn;
        } u;
        u.obj = dlsym(RTLD_NEXT, "execve");
        real_execve = u.fn;
    }
    if (real_execvpe == NULL) {
        union {
            void *obj;
            execvpe_fn_t fn;
        } u;
        u.obj = dlsym(RTLD_NEXT, "execvpe");
        real_execvpe = u.fn;
    }
    if (real_posix_spawn == NULL) {
        union {
            void *obj;
            posix_spawn_fn_t fn;
        } u;
        u.obj = dlsym(RTLD_NEXT, "posix_spawn");
        real_posix_spawn = u.fn;
    }
    if (real_posix_spawnp == NULL) {
        union {
            void *obj;
            posix_spawn_fn_t fn;
        } u;
        u.obj = dlsym(RTLD_NEXT, "posix_spawnp");
        real_posix_spawnp = u.fn;
    }
}

__attribute__((constructor))
static void init_host_env_restore(void)
{
    const char *appdir;
    const char *marker;
    const char *path_env;
    char resolved[PATH_MAX];
    size_t i;

    resolve_real_symbols();

    appdir = getenv("APPDIR");
    if (appdir != NULL && appdir[0] != '\0') {
        copy_trimmed_dir(saved_appdir_raw, sizeof(saved_appdir_raw), appdir);
        if (realpath(appdir, resolved) != NULL)
            copy_trimmed_dir(saved_appdir_real, sizeof(saved_appdir_real), resolved);
    }

    path_env = getenv("PATH");
    if (path_env != NULL && path_env[0] != '\0') {
        size_t len = strlen(path_env) + 1;
        saved_path = malloc(len);
        if (saved_path != NULL)
            memcpy(saved_path, path_env, len);
    }

    marker = getenv("PCMANFM_HOST_ENV_SAVED");
    if (marker == NULL || strcmp(marker, "1") != 0)
        return;

    for (i = 0; i < MANAGED_VAR_COUNT; i++) {
        const char *val = getenv(managed_vars[i].saved_var);
        if (val != NULL) {
            managed_vars[i].entry = make_env_entry(managed_vars[i].name,
                                                   managed_vars[i].name_len,
                                                   val);
            if (managed_vars[i].entry == NULL)
                return;
        }
    }

    host_env_saved = 1;
}

static int path_is_inside_dir(const char *path, const char *dir)
{
    size_t dir_len;

    if (path == NULL || dir == NULL || dir[0] == '\0')
        return 0;

    dir_len = strlen(dir);
    if (dir_len == 1 && dir[0] == '/')
        return path[0] == '/';

    if (strncmp(path, dir, dir_len) != 0)
        return 0;

    return path[dir_len] == '\0' || path[dir_len] == '/';
}

static const char *find_path_value(char *const envp[])
{
    size_t i;

    if (envp != NULL) {
        for (i = 0; envp[i] != NULL; i++) {
            if (strncmp(envp[i], "PATH=", 5) == 0 && envp[i][5] != '\0')
                return envp[i] + 5;
        }
    }

    if (saved_path != NULL && saved_path[0] != '\0')
        return saved_path;

    return "/usr/bin:/bin";
}

static int resolve_in_path(const char *file,
                           const char *path_val,
                           char *out,
                           size_t out_size)
{
    size_t file_len = strlen(file);
    const char *p = path_val;

    while (1) {
        const char *colon = strchr(p, ':');
        size_t dir_len = colon != NULL ? (size_t)(colon - p) : strlen(p);
        struct stat st;

        if (dir_len == 0) {
            if (file_len + 1 <= out_size) {
                memcpy(out, file, file_len + 1);
                if (stat(out, &st) == 0 && S_ISREG(st.st_mode) && access(out, X_OK) == 0)
                    return 1;
            }
        } else if (dir_len + 1 + file_len + 1 <= out_size) {
            memcpy(out, p, dir_len);
            if (out[dir_len - 1] == '/') {
                memcpy(out + dir_len, file, file_len + 1);
            } else {
                out[dir_len] = '/';
                memcpy(out + dir_len + 1, file, file_len + 1);
            }
            if (stat(out, &st) == 0 && S_ISREG(st.st_mode) && access(out, X_OK) == 0)
                return 1;
        }

        if (colon == NULL)
            break;
        p = colon + 1;
    }

    return 0;
}

__attribute__((noinline))
static int is_external_target(const char *file, int search_path, char *const envp[])
{
    const char *slash;
    const char *base;
    const char *candidate;
    char searched[PATH_MAX];
    char resolved[PATH_MAX];

    if (!host_env_saved || file == NULL || file[0] == '\0')
        return 0;

    if (saved_appdir_raw[0] == '\0' && saved_appdir_real[0] == '\0')
        return 0;

    slash = strrchr(file, '/');
    base = slash != NULL ? slash + 1 : file;
    if (strcmp(base, "xdg-open") == 0 || strcmp(base, "gio-launch-desktop") == 0)
        return 1;

    if (slash == NULL && search_path) {
        if (!resolve_in_path(file, find_path_value(envp), searched, sizeof(searched)))
            return 1;
        candidate = searched;
    } else {
        candidate = file;
    }

    if (path_is_inside_dir(candidate, saved_appdir_raw) ||
        path_is_inside_dir(candidate, saved_appdir_real))
        return 0;

    if (realpath(candidate, resolved) != NULL) {
        if (path_is_inside_dir(resolved, saved_appdir_raw) ||
            path_is_inside_dir(resolved, saved_appdir_real))
            return 0;
    }

    return 1;
}

static int is_managed_or_helper_env(const char *kv)
{
    size_t i;

    if (strncmp(kv, "PCMANFM_HOST_", 13) == 0)
        return 1;

    for (i = 0; i < MANAGED_VAR_COUNT; i++) {
        size_t len = managed_vars[i].name_len;
        if (strncmp(kv, managed_vars[i].name, len) == 0 && kv[len] == '=')
            return 1;
    }

    return 0;
}

static char **build_restored_envp(char *const envp[],
                                  char **stack_buf,
                                  size_t stack_cap,
                                  int *heap_allocated)
{
    size_t count = 0;
    size_t needed;
    size_t out_idx = 0;
    size_t i;
    char **out;

    *heap_allocated = 0;
    if (envp == NULL)
        return NULL;

    while (envp[count] != NULL)
        count++;

    needed = count + MANAGED_VAR_COUNT + 1;
    if (needed <= stack_cap) {
        out = stack_buf;
    } else {
        out = malloc(needed * sizeof(char *));
        if (out == NULL)
            return NULL;
        *heap_allocated = 1;
    }

    for (i = 0; i < count; i++) {
        if (!is_managed_or_helper_env(envp[i]))
            out[out_idx++] = envp[i];
    }

    for (i = 0; i < MANAGED_VAR_COUNT; i++) {
        if (managed_vars[i].entry != NULL)
            out[out_idx++] = managed_vars[i].entry;
    }

    out[out_idx] = NULL;
    return out;
}

static int dispatch_execve(const char *path, char *const argv[], char *const envp[])
{
    char *stack_env[STACK_ENV_CAP];
    char **clean_env = NULL;
    int heap_allocated = 0;
    int rc;

    if (real_execve == NULL)
        resolve_real_symbols();
    if (real_execve == NULL) {
        errno = ENOSYS;
        return -1;
    }

    if (envp != NULL && is_external_target(path, 0, envp))
        clean_env = build_restored_envp(envp, stack_env, STACK_ENV_CAP, &heap_allocated);

    rc = real_execve(path, argv, clean_env != NULL ? clean_env : envp);
    if (heap_allocated) {
        int saved_errno = errno;
        free(clean_env);
        errno = saved_errno;
    }
    return rc;
}

static int dispatch_execvpe(const char *file, char *const argv[], char *const envp[])
{
    char *stack_env[STACK_ENV_CAP];
    char **clean_env = NULL;
    int heap_allocated = 0;
    int rc;

    if (real_execvpe == NULL)
        resolve_real_symbols();
    if (real_execvpe == NULL) {
        errno = ENOSYS;
        return -1;
    }

    if (envp != NULL && is_external_target(file, 1, envp))
        clean_env = build_restored_envp(envp, stack_env, STACK_ENV_CAP, &heap_allocated);

    rc = real_execvpe(file, argv, clean_env != NULL ? clean_env : envp);
    if (heap_allocated) {
        int saved_errno = errno;
        free(clean_env);
        errno = saved_errno;
    }
    return rc;
}

static int dispatch_posix_spawn(posix_spawn_fn_t target_fn,
                                int search_path,
                                pid_t *pid,
                                const char *path,
                                const posix_spawn_file_actions_t *file_actions,
                                const posix_spawnattr_t *attrp,
                                char *const argv[],
                                char *const envp[])
{
    char *stack_env[STACK_ENV_CAP];
    char **clean_env = NULL;
    int heap_allocated = 0;
    int rc;

    if (target_fn == NULL)
        return ENOSYS;

    if (envp != NULL && is_external_target(path, search_path, envp))
        clean_env = build_restored_envp(envp, stack_env, STACK_ENV_CAP, &heap_allocated);

    rc = target_fn(pid, path, file_actions, attrp, argv, clean_env != NULL ? clean_env : envp);
    if (heap_allocated)
        free(clean_env);
    return rc;
}

__attribute__((noinline))
static int collect_and_exec(const char *path,
                            const char *arg,
                            va_list ap,
                            int has_envp,
                            int search_path)
{
    va_list ap_count;
    size_t argc = 1;
    size_t i;
    char *stack_argv[STACK_ARGV_CAP];
    char **argv;
    char *const *envp = environ;
    int heap_allocated = 0;
    int rc;

    if (arg == NULL) {
        stack_argv[0] = NULL;
        if (has_envp)
            envp = va_arg(ap, char *const *);
        return search_path ? dispatch_execvpe(path, stack_argv, envp)
                           : dispatch_execve(path, stack_argv, envp);
    }

    va_copy(ap_count, ap);
    while (va_arg(ap_count, char *) != NULL)
        argc++;
    va_end(ap_count);

    if (argc + 1 <= STACK_ARGV_CAP) {
        argv = stack_argv;
    } else {
        argv = malloc((argc + 1) * sizeof(char *));
        if (argv == NULL) {
            errno = ENOMEM;
            return -1;
        }
        heap_allocated = 1;
    }

    argv[0] = (char *)arg;
    for (i = 1; i < argc; i++)
        argv[i] = va_arg(ap, char *);
    (void)va_arg(ap, char *);
    argv[argc] = NULL;

    if (has_envp)
        envp = va_arg(ap, char *const *);

    rc = search_path ? dispatch_execvpe(path, argv, envp)
                     : dispatch_execve(path, argv, envp);
    if (heap_allocated) {
        int saved_errno = errno;
        free(argv);
        errno = saved_errno;
    }
    return rc;
}

__attribute__((visibility("default")))
int execve(const char *path, char *const argv[], char *const envp[])
{
    return dispatch_execve(path, argv, envp);
}

__attribute__((visibility("default")))
int execv(const char *path, char *const argv[])
{
    return dispatch_execve(path, argv, environ);
}

__attribute__((visibility("default")))
int execvpe(const char *file, char *const argv[], char *const envp[])
{
    return dispatch_execvpe(file, argv, envp);
}

__attribute__((visibility("default")))
int execvp(const char *file, char *const argv[])
{
    return dispatch_execvpe(file, argv, environ);
}

__attribute__((visibility("default")))
int execl(const char *path, const char *arg, ...)
{
    va_list ap;
    int rc;

    va_start(ap, arg);
    rc = collect_and_exec(path, arg, ap, 0, 0);
    va_end(ap);
    return rc;
}

__attribute__((visibility("default")))
int execle(const char *path, const char *arg, ...)
{
    va_list ap;
    int rc;

    va_start(ap, arg);
    rc = collect_and_exec(path, arg, ap, 1, 0);
    va_end(ap);
    return rc;
}

__attribute__((visibility("default")))
int execlp(const char *file, const char *arg, ...)
{
    va_list ap;
    int rc;

    va_start(ap, arg);
    rc = collect_and_exec(file, arg, ap, 0, 1);
    va_end(ap);
    return rc;
}

__attribute__((visibility("default")))
int posix_spawn(pid_t *restrict pid,
                const char *restrict path,
                const posix_spawn_file_actions_t *restrict file_actions,
                const posix_spawnattr_t *restrict attrp,
                char *const argv[restrict],
                char *const envp[restrict])
{
    if (real_posix_spawn == NULL)
        resolve_real_symbols();
    return dispatch_posix_spawn(real_posix_spawn, 0, pid, path, file_actions, attrp, argv, envp);
}

__attribute__((visibility("default")))
int posix_spawnp(pid_t *pid,
                 const char *file,
                 const posix_spawn_file_actions_t *file_actions,
                 const posix_spawnattr_t *attrp,
                 char *const argv[],
                 char *const envp[])
{
    if (real_posix_spawnp == NULL)
        resolve_real_symbols();
    return dispatch_posix_spawn(real_posix_spawnp, 1, pid, file, file_actions, attrp, argv, envp);
}
