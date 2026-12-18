/* SPDX-License-Identifier: BSD-2-Clause */
/* thr: what names do the threads of a process have?  pthread_mach_thread_np(pthread_self()) and mach_thread_self() of the main thread and of
 * a second thread, and thread_suspend / thread_resume of ANOTHER thread through the name that pthread_mach_thread_np gives for it.
 * libpas' scavenger (bmalloc, in WebContent) suspends every thread with a local cache; a name that darwinator read as "the calling thread" made
 * the scavenger park itself for ever while it held the heap lock, and the whole process stopped (WebContent in a window).
 * No SDK: only libSystem (libSystem.tbd).  Build: sh build.sh. */
extern int printf(const char *, ...); extern int fflush(void *); extern void *__stdoutp;
extern void *dlsym(void *, const char *);
#define P(...) (printf(__VA_ARGS__), fflush(__stdoutp))
typedef void *pthread_t;
static unsigned (*pmtnp)(pthread_t);
static pthread_t (*pself)(void);
static unsigned (*mts)(void);
static int (*tsus)(unsigned), (*tres)(unsigned);
static int (*pcreate)(pthread_t *, const void *, void *(*)(void *), void *);
static int (*pjoin)(pthread_t, void **);
static unsigned (*sleep_)(unsigned);
static volatile unsigned long counter, other_name, other_mts, go = 1;
static void *worker(void *a)
{
	other_name = pmtnp(pself()); other_mts = mts();
	P("second thread: pthread_mach_thread_np(self) %#x, mach_thread_self() %#x\n", (unsigned)other_name, (unsigned)other_mts);
	while (go) counter++;
	return 0;
}
static volatile unsigned long main_name, done2;
static void *worker2(void *a)
{
	int r = tsus((unsigned)main_name), r2 = tres((unsigned)main_name);
	P("worker2: thread_suspend(main) -> %d, thread_resume(main) -> %d\n", r, r2);
	done2 = 1;
	return 0;
}
int main(void)
{
	void *any = (void *)-2;
	pmtnp = dlsym(any, "pthread_mach_thread_np"); pself = dlsym(any, "pthread_self"); mts = dlsym(any, "mach_thread_self");
	tsus = dlsym(any, "thread_suspend"); tres = dlsym(any, "thread_resume"); pcreate = dlsym(any, "pthread_create"); pjoin = dlsym(any, "pthread_join"); sleep_ = dlsym(any, "sleep");
	P("main thread: pthread_mach_thread_np(self) %#x, mach_thread_self() %#x\n", pmtnp(pself()), mts());
	pthread_t t; pcreate(&t, 0, worker, 0);
	sleep_(1);
	pthread_t mt = pself();
	P("suspend the second thread (name %#x) from the main thread -> %d\n", (unsigned)other_name, tsus((unsigned)other_name));
	unsigned long c0 = counter; sleep_(1); unsigned long c1 = counter;
	P("counter moved %lu while it should be suspended (real Mach: 0; darwinator accepts and does nothing: > 0)\n", c1 - c0);
	P("resume -> %d\n", tres((unsigned)other_name));
	go = 0; pjoin(t, 0);
	/* a second thread suspends and resumes the MAIN thread through the name that pthread_mach_thread_np gives for it (what libpas does) */
	main_name = pmtnp(mt); done2 = 0;
	pthread_t t2; pcreate(&t2, 0, worker2, 0);
	sleep_(2);
	P("worker2 %s (it suspended the main thread through name %#x, then resumed it)\n", done2 ? "returned: OK" : "is stuck: FAIL (it parked itself)", (unsigned)main_name);
	return done2 ? 0 : 1;
	P("done\n");
	return 0;
}
