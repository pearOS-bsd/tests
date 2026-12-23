fbt:darwinator:darwin_getattrlist:entry
/execname == "com.apple.appkit.xp"/
{
	self->p = copyinstr(*(uint64_t *)(arg1));
	this->al = (char *)copyin(*(uint64_t *)(arg1 + 8), 24);
	self->c = *(uint32_t *)((char *)this->al + 4);
	self->v = *(uint32_t *)((char *)this->al + 8);
	self->d = *(uint32_t *)((char *)this->al + 12);
	self->f = *(uint32_t *)((char *)this->al + 16);
	self->k = *(uint32_t *)((char *)this->al + 20);
	self->o = *(uint64_t *)(arg1 + 32);
}
fbt:darwinator:darwin_getattrlist:return
/self->p != NULL/
{
	printf("getattrlist %s common %x vol %x dir %x file %x fork %x opts %x -> %d\n", self->p, self->c, self->v, self->d, self->f, self->k, (uint32_t)self->o, (int)arg1);
	self->p = 0;
}
