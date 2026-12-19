syscall::getattrlist:entry,
syscall::stat64:entry,
syscall::lstat64:entry,
syscall::open:entry,
syscall::open_nocancel:entry,
syscall::statfs64:entry,
syscall::readlink:entry
/strstr(execname, "com.apple.appkit") != NULL/
{
	self->p = copyinstr(arg0);
	self->f = probefunc;
}
syscall::getattrlist:return,
syscall::stat64:return,
syscall::lstat64:return,
syscall::open:return,
syscall::open_nocancel:return,
syscall::statfs64:return,
syscall::readlink:return
/self->p != NULL/
{
	printf("%s %s -> %d\n", self->f, self->p, (int)arg1);
	self->p = 0;
}
syscall::fsgetpath:entry
/strstr(execname, "com.apple.appkit") != NULL/
{
	self->id = arg3;
	self->have = 1;
}
syscall::fsgetpath:return
/self->have/
{
	printf("fsgetpath objid %d -> %d\n", self->id, (int)arg1);
	self->have = 0;
}
