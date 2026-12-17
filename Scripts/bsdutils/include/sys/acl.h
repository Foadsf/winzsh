/*
 * WinZsh: POSIX.1e ACLs for the BSD tools built with Cosmopolitan.
 *
 * Cosmopolitan has no ACL interface (Windows ACLs are not POSIX ACLs), so
 * every file reports "no extended ACL" and reads/writes fail with ENOTSUP.
 * The tools already treat that as "ACLs not supported here".  Used only when
 * the libc has no <sys/acl.h> of its own (the build passes -idirafter).
 */
#ifndef WINZSH_SYS_ACL_H
#define WINZSH_SYS_ACL_H

#include <errno.h>

typedef void *acl_t;
typedef unsigned int acl_type_t;

#define ACL_TYPE_ACCESS  0x8000
#define ACL_TYPE_DEFAULT 0x4000
#ifndef ACL_TYPE_NFS4
#define ACL_TYPE_NFS4    0x0
#endif

static inline acl_t acl_get_fd(int fd) { (void)fd; errno = ENOTSUP; return 0; }
static inline acl_t acl_get_file(const char *p, acl_type_t t)
{ (void)p; (void)t; errno = ENOTSUP; return 0; }
static inline int acl_set_fd(int fd, acl_t a)
{ (void)fd; (void)a; errno = ENOTSUP; return -1; }
static inline int acl_set_file(const char *p, acl_type_t t, acl_t a)
{ (void)p; (void)t; (void)a; errno = ENOTSUP; return -1; }
static inline int acl_free(void *a) { (void)a; return 0; }
static inline int acl_is_trivial_np(acl_t a, int *trivial)
{ (void)a; *trivial = 1; return 0; }

#endif
