/*
 * WinZsh: extended attributes for the BSD tools built with Cosmopolitan,
 * which has none.  Listing finds no attributes and the rest fail with
 * ENOTSUP, which cp(1) and mv(1) ignore.  Used only when the libc has no
 * <sys/xattr.h> of its own (the build passes -idirafter).
 */
#ifndef WINZSH_SYS_XATTR_H
#define WINZSH_SYS_XATTR_H

#include <errno.h>
#include <stddef.h>
#include <sys/types.h>

#define XATTR_CREATE  1
#define XATTR_REPLACE 2

static inline ssize_t listxattr(const char *p, char *l, size_t n)
{ (void)p; (void)l; (void)n; return 0; }
static inline ssize_t llistxattr(const char *p, char *l, size_t n)
{ (void)p; (void)l; (void)n; return 0; }
static inline ssize_t flistxattr(int fd, char *l, size_t n)
{ (void)fd; (void)l; (void)n; return 0; }
static inline ssize_t getxattr(const char *p, const char *k, void *v, size_t n)
{ (void)p; (void)k; (void)v; (void)n; errno = ENOTSUP; return -1; }
static inline ssize_t lgetxattr(const char *p, const char *k, void *v, size_t n)
{ (void)p; (void)k; (void)v; (void)n; errno = ENOTSUP; return -1; }
static inline ssize_t fgetxattr(int fd, const char *k, void *v, size_t n)
{ (void)fd; (void)k; (void)v; (void)n; errno = ENOTSUP; return -1; }
static inline int setxattr(const char *p, const char *k, const void *v, size_t n, int f)
{ (void)p; (void)k; (void)v; (void)n; (void)f; errno = ENOTSUP; return -1; }
static inline int lsetxattr(const char *p, const char *k, const void *v, size_t n, int f)
{ (void)p; (void)k; (void)v; (void)n; (void)f; errno = ENOTSUP; return -1; }
static inline int fsetxattr(int fd, const char *k, const void *v, size_t n, int f)
{ (void)fd; (void)k; (void)v; (void)n; (void)f; errno = ENOTSUP; return -1; }

#endif
