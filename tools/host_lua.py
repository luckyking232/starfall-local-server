"""Translate the fixed client's Lua 5.4 TextAssets for host regression tests."""


# Client opcode order from XL/xl_updata_tool/tools/lua/opmap at
# 5b9c4a050a88f216e657845e2cd3bb221738de73, version 134405862109014364.
CLIENT_OPS = """
move seti return return0 return1 gettable setfield newtable loadk self gettabup loadf
lfalseskip loadkx settable setupval loadi loadnil getfield loadfalse loadtrue settabup
vararg varargprep geti getupval addi addk subk mulk modk powk divk idivk bandk bork
bxork shri shli add sub mul mod pow div idiv band bor bxor shl shr mmbin mmbini mmbink
unm bnot not len concat close tbc jmp eq lt le eqk eqi lti lei gti gei test testset
call tailcall forloop closure forprep tforprep tforcall tforloop setlist extraarg
""".split()
# Stock order and seven-bit instruction field as defined in Lua 5.4 lopcodes.h.
STOCK_OPS = """
move loadi loadf loadk loadkx loadfalse lfalseskip loadtrue loadnil getupval setupval
gettabup gettable geti getfield settabup settable seti setfield newtable self addi
addk subk mulk modk powk divk idivk bandk bork bxork shri shli add sub mul mod pow
div idiv band bor bxor shl shr mmbin mmbini mmbink unm bnot not len concat close tbc
jmp eq lt le eqk eqi lti lei gti gei test testset call tailcall return return0 return1
forloop forprep tforprep tforcall tforloop setlist closure vararg varargprep extraarg
""".split()
OPCODES = tuple(STOCK_OPS.index(name) for name in CLIENT_OPS)
CLIENT_HEADER = bytes.fromhex("1b4c7561 00 19930d0a1a0a 040808 7856000000000000 0000000000287740")


class _Chunk:
    """Walk the prototype records described in Lua 5.4 lundump.c."""

    def __init__(self, payload: bytes):
        self.data = bytearray(payload)
        # Ignore the fixed header and the main closure's upvalue count.
        self.offset = len(CLIENT_HEADER) + 1

    def skip(self, size: int) -> int:
        start = self.offset
        self.offset += size
        if self.offset > len(self.data):
            raise ValueError("truncated Lua 5.4 prototype")
        return start

    def byte(self) -> int:
        return self.data[self.skip(1)]

    def unsigned(self) -> int:
        value = 0
        for _ in range(9):
            byte = self.byte()
            value = (value << 7) | (byte & 0x7F)
            if byte & 0x80:
                return value
        raise ValueError("oversized Lua 5.4 prototype field")

    def string(self) -> None:
        self.skip(max(0, self.unsigned() - 1))

    def translate_code(self) -> None:
        count = self.unsigned()
        start = self.skip(count * 4)
        for offset in range(start, self.offset, 4):
            instruction = self.data[offset]
            opcode = instruction & 0x7F
            if opcode >= len(OPCODES):
                raise ValueError(f"unknown client Lua opcode {opcode}")
            self.data[offset] = (instruction & 0x80) | OPCODES[opcode]

    def constants(self) -> None:
        for _ in range(self.unsigned()):
            tag = self.byte()
            if tag in (3, 19):
                self.skip(8)  # Integer or floating-point value.
            elif tag in (4, 20):
                self.string()
            elif tag not in (0, 1, 17):  # Nil, false and true have no payload.
                raise ValueError(f"unknown Lua 5.4 constant tag {tag}")

    def debug_info(self, upvalues: int) -> None:
        self.skip(self.unsigned())  # Relative line records are one byte each.
        for _ in range(self.unsigned()):  # Absolute line records.
            self.unsigned()
            self.unsigned()
        for _ in range(self.unsigned()):  # Locals.
            self.string()
            self.unsigned()
            self.unsigned()
        if count := self.unsigned():
            if count != upvalues:
                raise ValueError("unexpected Lua 5.4 upvalue name count")
            for _ in range(count):
                self.string()

    def prototype(self) -> None:
        self.string()  # Source name, omitted for child prototypes using the same source.
        self.unsigned()  # First source line.
        self.unsigned()  # Last source line.
        self.skip(3)  # Parameter count, vararg flag and stack size.
        self.translate_code()
        self.constants()
        upvalues = self.unsigned()
        self.skip(upvalues * 3)
        for _ in range(self.unsigned()):
            self.prototype()
        self.debug_info(upvalues)


def translate(payload: bytes) -> bytes:
    if not payload.startswith(b"\x1bLua\0"):
        return payload
    if not payload.startswith(CLIENT_HEADER):
        raise ValueError("unsupported client Lua 5.4 header")
    chunk = _Chunk(payload)
    chunk.prototype()
    if chunk.offset != len(payload):
        raise ValueError("unexpected bytes after the client Lua 5.4 prototype")
    chunk.data[4:4] = b"\x54"
    return bytes(chunk.data)
