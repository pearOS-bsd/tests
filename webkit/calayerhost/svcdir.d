fbt:darwinator:darwin_getdirentries64:entry
/execname == "com.apple.appkit.xp"/
{
	self->b = *(uint64_t *)(arg1 + 8);
	self->f = *(uint64_t *)(arg1);
}
fbt:darwinator:darwin_getdirentries64:return
/self->b && arg1 == 0/
{
	printf("DIR fd %d ret %d\n", self->f, arg1);
	tracemem(copyin(self->b, 200), 200);
	self->b = 0;
}
