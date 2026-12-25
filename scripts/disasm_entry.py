#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
反汇编 igdkmdn64.sys 的 DriverEntry，定位:
  - 它如何获取 DxgkInitialize / DxgkInitializeDisplayOnlyDriver
  - 有没有 WDDM 版本比较 / WddmUseLatest 分支
"""
import pefile, capstone, glob, re, struct

p = glob.glob(r"C:\Windows\System32\DriverStore\FileRepository\iigd_dch.inf_amd64_c3c81e1cd1fca1b6\igdkmdn64.sys")[0]
pe = pefile.PE(p, fast_load=True)
pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_IMPORT']])

ib = pe.OPTIONAL_HEADER.ImageBase
ep = pe.OPTIONAL_HEADER.AddressOfEntryPoint
print("ImageBase       : 0x%X" % ib)
print("EntryPoint RVA  : 0x%X" % ep)

# 建立 IAT 槽位 -> 函数名 映射
iat = {}
for entry in getattr(pe, "DIRECTORY_ENTRY_IMPORT", []):
    dll = entry.dll.decode(errors="ignore")
    for imp in entry.imports:
        if imp.name:
            iat[imp.address] = (dll, imp.name.decode(errors="ignore"))
print("IAT 槽位总数    : %d" % len(iat))
mm = [v for v in iat.items() if "MmGetSystemRoutineAddress" in v[1][1]]
print("MmGetSystemRoutineAddress 槽位:", ["0x%X" % k for k, _ in mm])

# 段信息
for s in pe.sections:
    nm = s.Name.decode(errors="ignore").strip("\x00")
    if nm in (".text", "PAGE", "INIT"):
        print("section %-8s VA=0x%X VSize=0x%X RawPtr=0x%X" %
              (nm, ib + s.VirtualAddress, s.Misc_VirtualSize, s.PointerToRawData))

# 反汇编入口点
data = pe.get_memory_mapped_image()
code = data[ep:ep + 400]
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_64)
md.detail = True

print("\n=== DriverEntry 前 %d 条指令 ===" % 120)
base_va = ib + ep
count = 0
for ins in md.disasm(code, base_va):
    line = "  0x%X  %-26s %s %s" % (ins.address, ins.bytes.hex()[:24], ins.mnemonic, ins.op_str)
    # 标注 call 目标
    note = ""
    if ins.mnemonic == "call" and "rip" in ins.op_str:
        m = re.search(r"\[rip \+ (0x[0-9a-f]+)\]", ins.op_str)
        if m:
            tgt = ins.address + ins.size + int(m.group(1), 16)
            if tgt in iat:
                note = "   <-- %s!%s" % iat[tgt]
            else:
                note = "   <-- 0x%X" % tgt
    print(line + note)
    count += 1
    if count >= 120:
        break
pe.close()
