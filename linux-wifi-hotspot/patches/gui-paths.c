// 仅供普通用户的 wihotspot-gui 使用。官方 GUI 没有配置目录或二维码路径选项。
#define _GNU_SOURCE
#include <dlfcn.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static char config[PATH_MAX], allowlist[PATH_MAX], qr[PATH_MAX];

static void make_path(char *out, const char *dir, const char *name)
{
    if (!dir || dir[0] != '/')
        _exit(126);
    int length = snprintf(out, PATH_MAX, "%s/%s", dir, name);
    if (length < 0 || length >= PATH_MAX)
        _exit(126);
}

__attribute__((constructor))
static void init_paths(void)
{
    // 本库只作为 GUI 的直接依赖加载，禁止在授权后端中使用。
    if (geteuid() == 0)
        _exit(126);

    make_path(config, getenv("HOME"), ".config/linux-wifi-hotspot/create_ap.conf");
    make_path(allowlist, getenv("HOME"), ".config/linux-wifi-hotspot/hostapd.accept");
    make_path(qr, getenv("WIHOTSPOT_SESSION"), "wihotspot_qr.png");
}

static const char *gui_path(const char *path)
{
    if (!path)
        return NULL;
    if (!strcmp(path, "/etc/create_ap.conf"))
        return config;
    if (!strcmp(path, "hostapd.accept") || !strcmp(path, "/etc/hostapd/hostapd.accept"))
        return allowlist;
    if (!strcmp(path, "/tmp/wihotspot_qr.png"))
        return qr;
    return path;
}

static void *next_symbol(const char *name)
{
    void *symbol = dlsym(RTLD_NEXT, name);
    if (!symbol)
        _exit(126);
    return symbol;
}

// 上游用 C++ 文件流读取配置，用 C 文件流读取白名单、生成二维码。
FILE *fopen(const char *path, const char *mode)
{
    FILE *(*original)(const char *, const char *) = next_symbol("fopen");
    return original(gui_path(path), mode);
}

FILE *fopen64(const char *path, const char *mode)
{
    FILE *(*original)(const char *, const char *) = next_symbol("fopen64");
    return original(gui_path(path), mode);
}

// 在 GTK 打开图片前传入会话文件名，避免图片加载器重新使用公共路径。
typedef struct _GtkImage GtkImage;
void gtk_image_set_from_file(GtkImage *image, const char *path)
{
    void (*original)(GtkImage *, const char *) = next_symbol("gtk_image_set_from_file");
    original(image, gui_path(path));
}
