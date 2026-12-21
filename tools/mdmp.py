# Minimal Windows minidump reader (x64): exception record, registers, modules, memory.
# Used for the 0.5.0 crash (dcs.*.dmp from Logs/dcs.log-*.zip); run with python3 -I.
import struct, sys
class Dump:
    def __init__(self, path):
        self.b = open(path, 'rb').read()
        sig, ver, n, rva = struct.unpack_from('<4sIII', self.b, 0)
        assert sig == b'MDMP', sig
        self.streams = {}
        for i in range(n):
            t, size, r = struct.unpack_from('<III', self.b, rva + 12 * i)
            self.streams.setdefault(t, []).append((size, r))
        self.mem = []      # (start, size, file_offset)
        for size, r in self.streams.get(5, []):
            cnt, = struct.unpack_from('<I', self.b, r)
            for i in range(cnt):
                s, ds, dr = struct.unpack_from('<QII', self.b, r + 4 + 16 * i)
                self.mem.append((s, ds, dr))
        for size, r in self.streams.get(9, []):
            cnt, base = struct.unpack_from('<QQ', self.b, r)
            off = base
            for i in range(cnt):
                s, ds = struct.unpack_from('<QQ', self.b, r + 16 + 16 * i)
                self.mem.append((s, ds, off)); off += ds
        self.mem.sort()
        self.modules = []
        for size, r in self.streams.get(4, []):
            cnt, = struct.unpack_from('<I', self.b, r)
            for i in range(cnt):
                o = r + 4 + 108 * i
                base, sz, ck, ts, nrva = struct.unpack_from('<QIIII', self.b, o)
                ln, = struct.unpack_from('<I', self.b, nrva)
                name = self.b[nrva + 4:nrva + 4 + ln].decode('utf-16-le')
                self.modules.append((base, sz, name))
        self.modules.sort()
    def read(self, addr, n):
        for s, ds, off in self.mem:
            if s <= addr < s + ds:
                k = min(n, s + ds - addr)
                return self.b[off + addr - s: off + addr - s + k]
        return None
    def module_of(self, addr):
        for base, sz, name in self.modules:
            if base <= addr < base + sz:
                return name.split('\\')[-1], addr - base
        return None, None
    def exception(self):
        size, r = self.streams[6][0]
        tid, = struct.unpack_from('<I', self.b, r)
        code, flags, rec, addr, npar = struct.unpack_from('<IIQQI', self.b, r + 8)
        info = struct.unpack_from('<15Q', self.b, r + 8 + 32)
        csize, crva = struct.unpack_from('<II', self.b, r + 8 + 32 + 120)
        return tid, code, addr, info[:npar], crva
    def context(self, crva):
        names = ['rax','rcx','rdx','rbx','rsp','rbp','rsi','rdi','r8','r9','r10','r11','r12','r13','r14','r15','rip']
        vals = struct.unpack_from('<17Q', self.b, crva + 0x78)
        regs = dict(zip(names, vals))
        xmm = [struct.unpack_from('<2Q', self.b, crva + 0x1A0 + 16 * i) for i in range(16)]
        return regs, xmm
