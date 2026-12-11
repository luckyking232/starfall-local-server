typedef unsigned long u64;
typedef unsigned int u32;
typedef long s64;

#define PATCH_PLAYER_DATA_PATH 1
#define PATCH_UPDATABLE 2

static long syscall3(long number, long first, long second, long third) {
    register long x0 __asm__("x0") = first;
    register long x1 __asm__("x1") = second;
    register long x2 __asm__("x2") = third;
    register long x8 __asm__("x8") = number;
    __asm__ volatile("svc 0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory", "cc");
    return x0;
}

static int encode_branch(u64 site, u64 target, u32 *instruction) {
    s64 displacement = (s64)(target - site);
    if ((displacement & 3) != 0 || displacement < -(1LL << 27) || displacement >= (1LL << 27)) {
        return 0;
    }
    *instruction = 0x94000000U | (((u64)displacement >> 2) & 0x03ffffffU);
    return 1;
}

static int instruction_is(u64 address, u32 expected, u32 replacement) {
    u32 actual = *(volatile u32 *)address;
    return actual == expected || actual == replacement;
}

static int write_instruction(u64 address, u32 replacement) {
    u64 page = address & ~4095UL;
    long result = syscall3(226, (long)page, 4096, 7);
    if (result != 0) {
        return 0;
    }
    *(volatile u32 *)address = replacement;
    __asm__ volatile("ic ivau, %0\n\tdsb sy\n\tisb" : : "r"(address) : "memory");
    result = syscall3(226, (long)page, 4096, 5);
    return result == 0 && *(volatile u32 *)address == replacement;
}

__attribute__((visibility("default")))
int Java_starfall_OfflineComponentFactory_nativeInstall(u64 base, int flags) {
    u64 path_site;
    u64 updatable_site;
    u32 path_instruction;
    if (base == 0 || (flags & ~(PATCH_PLAYER_DATA_PATH | PATCH_UPDATABLE)) != 0) {
        return -1;
    }
    if (flags == 0) {
        return 0;
    }
    path_site = base + 0x163469cUL;
    updatable_site = base + 0x1634124UL;
    if (!encode_branch(path_site, base + 0x1545f7cUL, &path_instruction)) {
        return -2;
    }
    if ((flags & PATCH_PLAYER_DATA_PATH) != 0 &&
        !instruction_is(path_site, 0x97fc462eU, path_instruction)) {
        return 1;
    }
    if ((flags & PATCH_UPDATABLE) != 0 &&
        !instruction_is(updatable_site, 0x3900a915U, 0x3900a91fU)) {
        return 2;
    }
    if ((flags & PATCH_PLAYER_DATA_PATH) != 0 && !write_instruction(path_site, path_instruction)) {
        return 3;
    }
    if ((flags & PATCH_UPDATABLE) != 0 && !write_instruction(updatable_site, 0x3900a91fU)) {
        return 4;
    }
    return 0;
}
