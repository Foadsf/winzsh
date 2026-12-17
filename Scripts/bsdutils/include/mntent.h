/*
 * WinZsh: <mntent.h> for df(1) built with Cosmopolitan.  Reads the Linux
 * mount table (/proc/self/mounts) where there is one; elsewhere setmntent()
 * fails and df(1) falls back to the paths given on its command line.  Used
 * only when the libc has no <mntent.h> of its own (the build passes
 * -idirafter).
 */
#ifndef WINZSH_MNTENT_H
#define WINZSH_MNTENT_H

#include <stdio.h>
#include <string.h>

#define _PATH_MOUNTED "/proc/self/mounts"
#ifndef MOUNTED
#define MOUNTED _PATH_MOUNTED
#endif

struct mntent {
    char *mnt_fsname;
    char *mnt_dir;
    char *mnt_type;
    char *mnt_opts;
    int mnt_freq;
    int mnt_passno;
};

static inline FILE *setmntent(const char *file, const char *mode)
{
    return fopen(file, mode);
}

static inline int endmntent(FILE *f)
{
    if (f)
        fclose(f);
    return 1;
}

static inline struct mntent *getmntent(FILE *f)
{
    static char line[4096];
    static struct mntent m;
    char *save, *field[4];
    int i;

    while (fgets(line, sizeof(line), f)) {
        if (*line == '#' || *line == '\n')
            continue;
        save = line;
        for (i = 0; i < 4; i++) {
            while (*save == ' ' || *save == '\t')
                save++;
            field[i] = save;
            while (*save && *save != ' ' && *save != '\t' && *save != '\n')
                save++;
            if (*save)
                *save++ = '\0';
        }
        if (!*field[0] || !*field[1])
            continue;
        m.mnt_fsname = field[0];
        m.mnt_dir = field[1];
        m.mnt_type = field[2];
        m.mnt_opts = field[3];
        m.mnt_freq = m.mnt_passno = 0;
        return &m;
    }
    return NULL;
}

static inline char *hasmntopt(const struct mntent *m, const char *opt)
{
    size_t n = strlen(opt);
    char *p = m->mnt_opts;

    while (p && *p) {
        if (!strncmp(p, opt, n) && (p[n] == '\0' || p[n] == ',' || p[n] == '='))
            return p;
        if ((p = strchr(p, ',')))
            p++;
    }
    return NULL;
}

#endif
