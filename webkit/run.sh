#!/bin/sh
# Runs the checks on a FreeBSD VM with the darwinator module loaded (kern.darwinator.dyld=1) and the cache disk's /System:  sh run.sh [DIR with the built programs, default .]
# Exit status: the number of failed groups.
D=${1:-.}; fail=0
t() {	# name, want-regex, command...
	n=$1; w=$2; shift 2
	out=$("$@" 2>&1); st=$?
	if echo "$out" | grep -Eq "$w"; then echo "ok   $n"; else echo "FAIL $n (status $st)"; echo "$out" | tail -5 | sed 's/^/     | /'; fail=$((fail + 1)); fi
}
t "kern: vm_map, stack, inherit, exception ports, fault delivery, uncaught exceptions" '^0 failure' $D/kern
t "kern nsdata: an exception raised in Foundation ends with SIGABRT" 'terminating due to uncaught exception' sh -c "$D/kern nsdata; test \$? -eq 134 && echo terminating due to uncaught exception"
t "jsc: main thread, JIT, no options (6*7, loop, wasm, wasm out of bounds)" 'test 0: 42.*test 1: 12195.*test 2: 42.*test 3: 7' sh -c "$D/jsc | tr '\n' ' '"
t "jsc t: the same on a second thread" 'test 3: 7' $D/jsc t
exit $fail
