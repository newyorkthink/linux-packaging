#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include <dlfcn.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef void (*cef_shutdown_fn_t)(void);

static int is_jrweb_real_process(void)
{
    char exe_path[PATH_MAX];
    ssize_t len = readlink("/proc/self/exe", exe_path, sizeof(exe_path) - 1);
    const char *base;

    if (len <= 0)
        return 0;

    exe_path[len] = '\0';
    base = strrchr(exe_path, '/');
    base = base ? base + 1 : exe_path;
    return strcmp(base, "JRWeb.real") == 0;
}

__attribute__((visibility("default")))
void cef_shutdown(void)
{
    const char *skip = getenv("JRIVER_CEF_SKIP_SHUTDOWN");
    cef_shutdown_fn_t real_shutdown;

    if (skip && *skip && is_jrweb_real_process())
        return;

    real_shutdown = (cef_shutdown_fn_t)dlsym(RTLD_NEXT, "cef_shutdown");
    if (real_shutdown)
        real_shutdown();
}
