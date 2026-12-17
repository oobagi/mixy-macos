// Chrome owns this process and frames each message with a 32-bit length.
// Forward bytes unchanged to the current user's Mixy socket.
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <poll.h>
#include <errno.h>
#include <signal.h>

int main(void) {
    struct sockaddr_un addr = {.sun_family = AF_UNIX};
    if (!getenv("HOME") || snprintf(addr.sun_path, sizeof addr.sun_path,
        "%s/Library/Application Support/Mixy/control.sock", getenv("HOME")) >= sizeof addr.sun_path) return 1;
    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0 || connect(fd, (struct sockaddr *)&addr, sizeof addr)) return 1;
    signal(SIGPIPE, SIG_IGN);
    struct pollfd sources[] = {{STDIN_FILENO, POLLIN, 0}, {fd, POLLIN, 0}};
    char buf[8192];
    while (poll(sources, 2, -1) > 0) {
        for (int i = 0; i < 2; ++i) {
            if (!sources[i].revents) continue;
            ssize_t count = read(sources[i].fd, buf, sizeof buf);
            if (count <= 0) return 0;
            for (ssize_t offset = 0; offset < count;) {
                ssize_t n = write(i ? STDOUT_FILENO : fd, buf + offset, count - offset);
                if (n <= 0) return 1;
                offset += n;
            }
        }
    }
    return 0;
}
