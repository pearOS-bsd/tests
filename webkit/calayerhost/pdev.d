fbt:darwinator:darwin_getattrlist:entry
/execname == "fidsprobe"/
{
	self->path = copyinstr(*(uint64_t *)arg1);
	self->buf = *(uint64_t *)(arg1 + 16);
	self->al = *(uint64_t *)(arg1 + 8);
	self->opts = *(uint64_t *)(arg1 + 32);
}
fbt:darwinator:darwin_getattrlist:entry
/execname == "fidsprobe" && strstr(self->path, "/dev") != NULL/
{
	self->go = 1;
	printf("getattrlist %s opts %x cmn %x vol %x dir %x file %x fork %x\n", self->path, self->opts,
	    *(uint32_t *)copyin(self->al + 4, 4), *(uint32_t *)copyin(self->al + 8, 4), *(uint32_t *)copyin(self->al + 12, 4),
	    *(uint32_t *)copyin(self->al + 16, 4), *(uint32_t *)copyin(self->al + 20, 4));
}
fbt:darwinator:darwin_getattrlist:return
/self->go/
{
	printf("  ret %d\n", (int)arg1);
	tracemem(copyin(self->buf, 256), 256);
	self->go = 0;
}
