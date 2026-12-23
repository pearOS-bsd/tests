syscall::getattrlist:entry
/strstr(execname, "com.apple.appkit") != NULL/
{
	self->p = copyinstr(arg0);
	this->al = (char *)copyin(arg1, 24);
	self->c = *(uint32_t *)((char *)this->al + 4);
	self->v = *(uint32_t *)((char *)this->al + 8);
	self->d = *(uint32_t *)((char *)this->al + 12);
	self->f = *(uint32_t *)((char *)this->al + 16);
	self->k = *(uint32_t *)((char *)this->al + 20);
}
syscall::getattrlist:return
/self->p != NULL/
{
	printf("getattrlist %s common %x vol %x dir %x file %x fork %x -> %d\n", self->p, self->c, self->v, self->d, self->f, self->k, (int)arg1);
	self->p = 0;
}
syscall::stat64:entry,
syscall::lstat64:entry,
syscall::statfs64:entry,
syscall::readlink:entry,
syscall::access:entry,
syscall::open:entry,
syscall::open_nocancel:entry
/strstr(execname, "com.apple.appkit") != NULL/
{
	self->q = copyinstr(arg0);
	self->qf = probefunc;
}
syscall::stat64:return,
syscall::lstat64:return,
syscall::statfs64:return,
syscall::readlink:return,
syscall::access:return,
syscall::open:return,
syscall::open_nocancel:return
/self->q != NULL/
{
	printf("%s %s -> %d\n", self->qf, self->q, (int)arg1);
	self->q = 0;
}
syscall::getfsstat64:entry,
syscall::getattrlistbulk:entry,
syscall::fsgetpath:entry
/strstr(execname, "com.apple.appkit") != NULL/
{
	printf("%s\n", probefunc);
}
