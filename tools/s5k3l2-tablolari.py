import struct, sys
d=open(sys.argv[1],'rb').read()
def table(off):
    out=[]
    while True:
        a,v,dl=struct.unpack_from('<HHI',d,off)
        if a==0 and v==0: break
        out.append((a,v,dl)); off+=8
    return out
def emit(name,t):
    s="static const struct cci_reg_sequence %s[] = {\n"%name
    for a,v,dl in t:
        assert dl==0 and v<=0xff, (name,a,v,dl)
        s+="\t{ CCI_REG8(0x%04x), 0x%02x },\n"%(a,v)
    return s+"};\n\n"
ia=table(0x6e00)
out="/* SPDX-License-Identifier: GPL-2.0 */\n/*\n * S5K3L2 register tables, extracted from the vendor libmmcamera_s5k3l2_olqba28.so\n * of the General Mobile GM 5 Plus (byte writes, Samsung indirect 0x6028/0x602a/0x6f12).\n */\n\n"
out+=emit("s5k3l2_init_reset",ia[:6])
out+=emit("s5k3l2_init_a",ia[6:])
out+=emit("s5k3l2_init_b",table(0xae10))
out+=emit("s5k3l2_init_c",table(0xee20))
out+=emit("s5k3l2_4208x3120_regs",table(0x3eee4))
out+=emit("s5k3l2_2104x1560_regs",table(0x42ef4))
out+=emit("s5k3l2_1920x1080_regs",table(0x46f04))
open(sys.argv[2],'w').write(out)
print(len(ia), "ok")
