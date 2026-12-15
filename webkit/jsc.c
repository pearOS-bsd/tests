/* SPDX-License-Identifier: BSD-2-Clause */
/* JavaScriptCore of the cache: C API, a hot loop (all JIT tiers) and a tiny wasm module.  `jsc t` runs on a second thread. */
extern int printf(const char *, ...);
extern void *dlopen(const char *, int);
extern void *dlsym(void *, const char *);
extern char *dlerror(void);
extern void *__stdoutp; extern int fflush(void *);
typedef void *(*newctx_t)(void *); typedef void *(*str_t)(const char *);
typedef void *(*eval_t)(void *, void *, void *, void *, int, void **);
typedef double (*num_t)(void *, void *, void **);
typedef unsigned long (*mono_t)(void);
extern int pthread_create(void **, void *, void *(*)(void *), void *); extern int pthread_join(void *, void **);
extern void *pthread_self(void); extern void *pthread_get_stackaddr_np(void *); extern unsigned long pthread_get_stacksize_np(void *);
extern int getrlimit(int, unsigned long long *); extern int strcmp(const char *, const char *);
static void stk(const char *w) { char c; unsigned long long rl[2]; getrlimit(3, rl); void *t = pthread_self();
  printf("%s: sp %p stackaddr %p size %#lx rlimit %#llx/%#llx\n", w, (void *)&c, pthread_get_stackaddr_np(t), pthread_get_stacksize_np(t), rl[0], rl[1]); fflush(__stdoutp); }
static int run(void);
static void *thr(void *a) { stk("thread"); run(); return 0; }
int main(int argc, char **argv)
{
	stk("main"); fflush(__stdoutp);
	if (argc > 1) { void *t; pthread_create(&t, 0, thr, 0); pthread_join(t, 0); return 0; }
	return run();
}
static int run(void)
{
	void *h = dlopen("/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/JavaScriptCore", 2);
	if (!h) { printf("dlopen: %s\n", dlerror()); return 1; }
	newctx_t nc = (newctx_t)dlsym(h, "JSGlobalContextCreate");
	str_t st = (str_t)dlsym(h, "JSStringCreateWithUTF8CString");
	eval_t ev = (eval_t)dlsym(h, "JSEvaluateScript");
	num_t num = (num_t)dlsym(h, "JSValueToNumber");
	void *ctx = nc(0), *exc = 0;
	printf("context %p\n", ctx);
	const char *src[] = { "6*7",
	    "(function(){function f(i){return i*3+1}var s=0;for(var i=0;i<30000000;i++)s=(s+f(i))%1000003;return s})()",
	    "var w=new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,7,5,1,1,102,0,0,10,6,1,4,0,65,42,11]);new WebAssembly.Instance(new WebAssembly.Module(w)).exports.f()",
	    "var w=new Uint8Array([0,97,115,109,1,0,0,0,1,6,1,96,1,127,1,127,3,2,1,0,5,3,1,0,1,7,5,1,1,102,0,0,10,9,1,7,0,32,0,40,2,0,11]);var f=new WebAssembly.Instance(new WebAssembly.Module(w)).exports.f;var r=[f(8)];try{f(2147483640)}catch(e){r.push(e.name)}; r[1]==='RuntimeError'?7:0" };
	for (int i = 0; i < 4; i++) {
		exc = 0;
		void *v = ev(ctx, st(src[i]), 0, 0, 1, &exc);
		if (!v) printf("test %d: exception\n", i); else printf("test %d: %g\n", i, num(ctx, v, 0)); fflush(__stdoutp);
	}
	return 0;
}
