#include <limits.h>
#include <mach-o/dyld.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/*
 * 极简原生 macOS 启动器入口：
 * 动态定位当前 .app bundle 内的 ../Resources/launch.sh 并 exec 执行，
 * 无任何硬编码用户路径，兼容 Apple Silicon 与 Intel 架构。
 */
int main(int argc, char *argv[]) {
  (void)argc;
  (void)argv;

  char exe_path[PATH_MAX];
  uint32_t size = sizeof(exe_path);
  if (_NSGetExecutablePath(exe_path, &size) != 0) {
    return 1;
  }

  char resolved[PATH_MAX];
  if (realpath(exe_path, resolved) == NULL) {
    strncpy(resolved, exe_path, sizeof(resolved) - 1);
    resolved[sizeof(resolved) - 1] = '\0';
  }

  /* 去掉末尾 executable 文件名 -> Contents/MacOS */
  char *slash = strrchr(resolved, '/');
  if (!slash) {
    return 1;
  }
  *slash = '\0';

  /* 去掉 MacOS -> Contents */
  slash = strrchr(resolved, '/');
  if (!slash) {
    return 1;
  }
  *slash = '\0';

  char script_path[PATH_MAX];
  int written = snprintf(script_path, sizeof(script_path), "%s/Resources/launch.sh", resolved);
  if (written <= 0 || (size_t)written >= sizeof(script_path)) {
    return 1;
  }

  char *args[] = {"/bin/sh", script_path, NULL};
  execv("/bin/sh", args);
  return 1;
}
