/* httpd: a tiny web server for the pearOS VM (a FreeBSD program).  The ISO has no usable python or perl standard library, and a server that handles one
 * connection at a time hangs when the browser opens a second, idle connection first (WebKit's Networking process does: a preconnect that sends nothing).
 *   httpd PORT FILE [LOG]: every connection is served by a child; any GET gets FILE (text/html), the request lines are appended to LOG.
 * cc -o httpd httpd.c */
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int
main(int argc, char **argv)
{
	int s, on = 1;
	struct sockaddr_in a = { .sin_family = AF_INET };
	char *body;
	long len;
	FILE *f;

	if (argc < 3) { fprintf(stderr, "usage: httpd PORT FILE [LOG]\n"); return 2; }
	if ((f = fopen(argv[2], "r")) == NULL) { perror(argv[2]); return 1; }
	fseek(f, 0, SEEK_END); len = ftell(f); fseek(f, 0, SEEK_SET);
	body = malloc(len + 1);
	if (fread(body, 1, len, f) != (size_t)len) { perror("read"); return 1; }
	fclose(f);
	signal(SIGCHLD, SIG_IGN);
	signal(SIGPIPE, SIG_IGN);
#ifdef __FreeBSD__
	a.sin_len = sizeof(a);
#endif
	a.sin_port = htons(atoi(argv[1]));
	a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
	s = socket(AF_INET, SOCK_STREAM, 0);
	setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &on, sizeof(on));
	if (bind(s, (struct sockaddr *)&a, sizeof(a)) != 0 || listen(s, 32) != 0) { perror("listen"); return 1; }
	for (;;) {
		int c = accept(s, NULL, NULL);
		char req[4096], hdr[256];
		size_t n = 0;

		if (c < 0)
			continue;
		if (fork() != 0) { close(c); continue; }
		close(s);
		/* read until the blank line that ends the request headers (an idle connection waits here) */
		while (n < sizeof(req) - 1) {
			ssize_t r = read(c, req + n, sizeof(req) - 1 - n);
			if (r <= 0)
				_exit(0);
			n += r;
			req[n] = 0;
			if (strstr(req, "\r\n\r\n") != NULL)
				break;
		}
		if (argc > 3) {
			FILE *l = fopen(argv[3], "a");
			char *e = strstr(req, "\r\n");
			if (l != NULL) { fprintf(l, "%.*s\n", (int)(e ? e - req : 60), req); fclose(l); }
		}
		snprintf(hdr, sizeof(hdr), "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %ld\r\nConnection: close\r\n\r\n", len);
		write(c, hdr, strlen(hdr));
		write(c, body, len);
		close(c);
		_exit(0);
	}
}
