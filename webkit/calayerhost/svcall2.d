fbt:darwinator:darwin_*:entry
/execname == "com.apple.appkit.xp"/
{
	printf("%s\n", probefunc);
}
fbt:darwinator:darwin_fsgetpath:entry
/execname == "com.apple.appkit.xp"/
{
	self->a = arg1;
}
fbt:darwinator:darwin_fsgetpath:return
/self->a/
{
	printf("fsgetpath objid %d -> %d\n", *(uint64_t *)(self->a + 24), arg1);
	self->a = 0;
}
