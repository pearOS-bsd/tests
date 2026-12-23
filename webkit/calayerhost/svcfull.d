fbt:darwinator:darwin_stat64:entry,
fbt:darwinator:darwin_lstat64:entry,
fbt:darwinator:darwin_getattrlist:entry,
fbt:darwinator:darwin_open:entry,
fbt:darwinator:darwin_statfs64:entry
/execname == "com.apple.appkit.xp"/
{
	self->p = copyinstr(*(uint64_t *)(arg1));
	self->f = probefunc;
}
fbt:darwinator:darwin_stat64:return,
fbt:darwinator:darwin_lstat64:return,
fbt:darwinator:darwin_getattrlist:return,
fbt:darwinator:darwin_open:return,
fbt:darwinator:darwin_statfs64:return
/self->p != NULL/
{
	printf("%s %s -> %d\n", self->f, self->p, (int)arg1);
	self->p = 0;
}
fbt:darwinator:darwin_fsgetpath:entry
/execname == "com.apple.appkit.xp"/
{
	self->a = arg1;
}
fbt:darwinator:darwin_fsgetpath:return
/self->a/
{
	printf("fsgetpath objid %d -> %d\n", *(uint64_t *)(self->a + 24), (int)arg1);
	self->a = 0;
}
