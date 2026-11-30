//
//  ptrace_jit.c
//  Reynard
//
//  Created by Minh Ton on 12/4/26.
//

// https://github.com/opa334/TrollStore/blob/88424f683b2a08f34a3f88985f790f97d84ce1df/RootHelper/jit.m

#include <errno.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/param.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#define PT_DETACH 11
#define PT_ATTACHEXC 14
#define CS_DEBUGGED 0x10000000
#define PROC_PIDPATHINFO_MAXSIZE (4 * MAXPATHLEN)

int csops(pid_t pid, unsigned int ops, void *useraddr, size_t usersize);
int ptrace(int request, pid_t pid, caddr_t addr, int data);
extern int proc_pidpath(int pid, void *buffer, uint32_t buffersize);

static int pathMatchesLiteralOrResolved(const char *actualPath, const char *expectedPath) {
    if (strcmp(actualPath, expectedPath) == 0) {
        return 1;
    }

    char resolvedExpected[PROC_PIDPATHINFO_MAXSIZE];
    if (realpath(expectedPath, resolvedExpected) != NULL &&
        strcmp(actualPath, resolvedExpected) == 0) {
        return 1;
    }

    return 0;
}

static int pathHasSuffix(const char *path, const char *suffix) {
    size_t pathLen = strlen(path);
    size_t suffixLen = strlen(suffix);
    if (pathLen < suffixLen) {
        return 0;
    }
    return strcmp(path + (pathLen - suffixLen), suffix) == 0;
}

int isBeingDebugged(pid_t pid) {
    uint32_t flags = 0;
    csops(pid, 0, &flags, sizeof(flags));
    return (flags & CS_DEBUGGED) != 0;
}

int main(int argc, char *argv[]) {
    if (argc != 2) {
        fprintf(stderr, "Usage: %s <pid>\n", argc > 0 ? argv[0] : "ptrace_jit");
        return 1;
    }

    errno = 0;
    char *end = NULL;
    long parsed = strtol(argv[1], &end, 10);
    if (end == argv[1] || *end != '\0' || errno != 0 || parsed <= 1 || parsed > INT32_MAX) {
        fprintf(stderr, "Invalid pid argument.\n");
        return 1;
    }
    pid_t pid = (pid_t)parsed;

    int invokedSetuidRoot = (getuid() != 0 && geteuid() == 0);
    if (invokedSetuidRoot) {
        setgid(0);
        setuid(0);
    }

    if (getuid() != 0) {
        fprintf(stderr, "This helper must be run as root.\n");
        return 1;
    }

    if (kill(pid, 0) == -1 && errno == ESRCH) {
        fprintf(stderr, "Target pid %d already exited.\n", pid);
        return ESRCH;
    }

    char parentPath[PROC_PIDPATHINFO_MAXSIZE];
    if (proc_pidpath(getppid(), parentPath, sizeof(parentPath)) <= 0) {
        fprintf(stderr, "Unable to resolve caller path.\n");
        return 1;
    }

    char targetPath[PROC_PIDPATHINFO_MAXSIZE];
    if (proc_pidpath(pid, targetPath, sizeof(targetPath)) <= 0) {
        int pathErr = errno;
        if (pathErr == ESRCH || (kill(pid, 0) == -1 && errno == ESRCH)) {
            fprintf(stderr, "Target pid %d exited before proc_pidpath.\n", pid);
            return ESRCH;
        }
        fprintf(stderr, "Unable to resolve target pid %d path.\n", pid);
        return 1;
    }

    const char *appPath = "/Applications/Reynard.app/Reynard";
    const char *helperPath = "/Applications/Reynard.app/PlugIns/Reynard Helper.appex/Reynard Helper";

    if (invokedSetuidRoot) {
        if (!pathMatchesLiteralOrResolved(parentPath, appPath)) {
            fprintf(stderr, "Unauthorized caller.\n");
            return 1;
        }
        if (!pathMatchesLiteralOrResolved(targetPath, appPath) &&
            !pathMatchesLiteralOrResolved(targetPath, helperPath)) {
            fprintf(stderr, "Unauthorized target pid %d.\n", pid);
            return 1;
        }
    } else {
        if (!pathHasSuffix(parentPath, "/Reynard.app/Reynard")) {
            fprintf(stderr, "Unauthorized caller.\n");
            return 1;
        }
        if (!pathHasSuffix(targetPath, "/Reynard.app/Reynard") &&
            !pathHasSuffix(targetPath, "/Reynard.app/PlugIns/Reynard Helper.appex/Reynard Helper")) {
            fprintf(stderr, "Unauthorized target pid %d.\n", pid);
            return 1;
        }
    }

    if (isBeingDebugged(pid)) {
        fprintf(stderr, "Process %d is already debugged.\n", pid);
        return 0;
    }

    int attachError = 0;
    int attached = 0;
    for (int attempt = 0; attempt < 200; attempt++) {
        if (isBeingDebugged(pid)) {
            fprintf(stderr, "Process %d is already debugged.\n", pid);
            return 0; // Not an error, just nothing to do
        }

        if (kill(pid, 0) == -1 && errno == ESRCH) {
            fprintf(stderr, "Target pid %d exited before PT_ATTACHEXC.\n", pid);
            return ESRCH;
        }

        if (ptrace(PT_ATTACHEXC, pid, 0, 0) == 0) {
            attached = 1;
            break;
        }

        attachError = errno;
        if (attachError == ESRCH) {
            return ESRCH;
        }
        if (attachError != EBUSY && attachError != EAGAIN && attachError != EINTR) {
            break;
        }
        usleep(5000);
    }

    if (!attached) {
        fprintf(stderr, "PT_ATTACHEXC failed for pid %d: %s\n", pid, strerror(attachError));
        return attachError;
    }

    int detachError = EBUSY;
    int detached = 0;
    int sentSigstop = 0;
    for (int attempt = 0; attempt < 700; attempt++) {
        int status = 0;
        pid_t w = waitpid(pid, &status, WUNTRACED | WNOHANG);
        if (w == pid && (WIFEXITED(status) || WIFSIGNALED(status))) {
            fprintf(stderr, "Process %d exited before PT_DETACH.\n", pid);
            return ESRCH;
        }

        if (ptrace(PT_DETACH, pid, 0, 0) == 0) {
            detached = 1;
            break;
        }

        detachError = errno;
        if (detachError == ESRCH || (kill(pid, 0) == -1 && errno == ESRCH)) {
            fprintf(stderr, "Process %d exited during PT_DETACH.\n", pid);
            return ESRCH;
        }
        if (detachError == EBUSY && attempt == 100 && !sentSigstop) {
            sentSigstop = 1;
            kill(pid, SIGSTOP);
        }
        if (detachError != EBUSY && detachError != EAGAIN && detachError != EINTR) {
            break;
        }
        usleep(5000);
    }

    if (!detached) {
        if (detachError == EINVAL && isBeingDebugged(pid)) {
            return 0;
        }
        fprintf(stderr, "PT_DETACH failed for pid %d: %s\n", pid, strerror(detachError));
        return detachError;
    }

    return 0;
}
