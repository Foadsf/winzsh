/* WinZsh: see <sys/acl.h>.  No file has an extended ACL. */
#ifndef WINZSH_ACL_LIBACL_H
#define WINZSH_ACL_LIBACL_H

#include <sys/acl.h>

static inline int acl_extended_fd(int fd) { (void)fd; return 0; }
static inline int acl_extended_file(const char *p) { (void)p; return 0; }
static inline int acl_extended_file_nofollow(const char *p) { (void)p; return 0; }

#endif
