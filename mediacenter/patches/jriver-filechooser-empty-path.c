#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif

#include <dlfcn.h>
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

/* GTK3 的 GtkFileChooser 不透明类型；gboolean 的 ABI 为 int。 */
typedef struct _GtkFileChooser GtkFileChooser;
typedef int (*set_current_folder_fn_t)(GtkFileChooser *, const char *);
typedef int (*fc_init_fn_t)(void);
static set_current_folder_fn_t real_set_current_folder;
static pthread_once_t gtk_once = PTHREAD_ONCE_INIT;

__attribute__((visibility("default")))
int gtk_file_chooser_set_current_folder(GtkFileChooser *chooser, const char *filename);

/* 在主线程进入 dlopen("libJRImage.so") 前预初始化 Fontconfig，避免静态构造函数内
 * libpangoft2 工作线程在 _dl_load_lock 被占用时触发 libfreetype 动态加载 HarfBuzz 导致 AB-BA 死锁。 */
static void preinit_fontconfig(void)
{
    int saved_errno = errno;
    void *fc = dlopen("libfontconfig.so.1", RTLD_LAZY | RTLD_LOCAL);
    if (fc != NULL) {
        fc_init_fn_t fc_init = (fc_init_fn_t)dlsym(fc, "FcInit");
        if (fc_init != NULL)
            (void)fc_init();
    }
    (void)dlerror();
    errno = saved_errno;
}

/* 主进程加载后立即恢复原 LD_PRELOAD，避免把本兼容库传给 JRWeb 或外部子进程，并在进入 main 前预初始化 Fontconfig。 */
__attribute__((constructor))
static void restore_preload_environment(void)
{
    const char *saved = getenv("JRIVER_FILECHOOSER_SAVED_PRELOAD");
    if (saved != NULL) {
        if ((*saved ? setenv("LD_PRELOAD", saved, 1) : unsetenv("LD_PRELOAD")) != 0 ||
            unsetenv("JRIVER_FILECHOOSER_SAVED_PRELOAD") != 0) {
            perror("JRiver: restore preload environment");
            _exit(127);
        }
    }
    preinit_fontconfig();
}

static void resolve_gtk(void)
{
    /* 优先经 RTLD_NEXT 解析；若 GTK 以 RTLD_LOCAL 延迟加载，再从已加载的 libgtk-3.so.0 获取真实函数。 */
    real_set_current_folder = (set_current_folder_fn_t)dlsym(RTLD_NEXT, "gtk_file_chooser_set_current_folder");
    if (real_set_current_folder == gtk_file_chooser_set_current_folder)
        real_set_current_folder = NULL;
    if (real_set_current_folder == NULL) {
        void *gtk = dlopen("libgtk-3.so.0", RTLD_LAZY | RTLD_NOLOAD);
        if (gtk != NULL)
            real_set_current_folder = (set_current_folder_fn_t)dlsym(gtk, "gtk_file_chooser_set_current_folder");
    }
    if (real_set_current_folder == NULL || real_set_current_folder == gtk_file_chooser_set_current_folder) {
        fputs("JRiver: cannot resolve GTK file chooser function\n", stderr);
        _exit(127);
    }
}

__attribute__((visibility("default")))
int gtk_file_chooser_set_current_folder(GtkFileChooser *chooser, const char *filename)
{
    pthread_once(&gtk_once, resolve_gtk);
    if (filename != NULL && filename[0] == '\0') {
        const char *home = getenv("HOME");
        filename = (home != NULL && home[0] == '/') ? home : "/";
    }
    return real_set_current_folder(chooser, filename);
}
