// Zig 0.13 links this glibc DSO without GCC's crtbeginS.o. Run only this
// library's registered C++ destructors before dlclose unmaps their code.
extern char __dso_handle __attribute__((visibility("hidden")));
extern void __cxa_finalize(void *);
__attribute__((destructor)) static void finalize_melonds(void)
{
    __cxa_finalize(&__dso_handle);
}
