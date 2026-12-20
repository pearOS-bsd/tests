syscall::getattrlist:entry
/execname == "fidsprobe" && strstr(copyinstr(arg0), "/dev") != NULL/
{
	self->go = 1;
	self->buf = arg2;
	self->bs = arg3;
	printf("getattrlist %s opts %x cmn %x vol %x dir %x file %x fork %x\n", copyinstr(arg0), arg4,
	    *(uint32_t *)copyin(arg1 + 4, 4), *(uint32_t *)copyin(arg1 + 8, 4), *(uint32_t *)copyin(arg1 + 12, 4),
	    *(uint32_t *)copyin(arg1 + 16, 4), *(uint32_t *)copyin(arg1 + 20, 4));
}
syscall::getattrlist:return
/self->go/
{
	printf("  ret %d\n", (int)arg1);
	tracemem(copyin(self->buf, 256), 256);
	self->go = 0;
}
syscall::statfs64:entry,
syscall::lstat64:entry,
syscall::stat64:entry
/execname == "fidsprobe" && strstr(copyinstr(arg0), "/dev") != NULL/
{
	printf("%s %s\n", probefunc, copyinstr(arg0));
}
