fbt:darwinator:darwin_fsgetpath:entry
/execname == "com.apple.appkit.xp"/
{
	self->a = arg1;
	self->fs = *(uint64_t *)(arg1 + 16);
}
fbt:darwinator:darwin_fsgetpath:return
/self->a/
{
	printf("fsgetpath objid %d -> %d %s\n", *(uint64_t *)(self->a + 24), arg1, arg1 == 0 ? copyinstr(*(uint64_t *)(self->a)) : "-");
	self->a = 0;
}
fbt:darwinator:darwin_getattrlist:entry
/execname == "com.apple.appkit.xp"/
{
	self->p = copyinstr(*(uint64_t *)(arg1));
}
fbt:darwinator:darwin_getattrlist:return
/self->p != NULL/
{
	printf("getattrlist %s -> %d\n", self->p, (int)arg1);
	self->p = 0;
}
