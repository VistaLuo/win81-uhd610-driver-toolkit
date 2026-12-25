#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Intel 15.45.5174 (21.20.16.5174) 官方驱动 -> 支持 UHD 600 / UHD 610 的 Win8.1 魔改包

依据（实测）:
  官方 15.45.5174 的 igdkmd64.sys 里已经含有 8 代核显与 Gemini Lake 的设备表:
      DEV_3E90 x31, DEV_3E93 x21, DEV_3EA1 x27  (UHD 610)
      DEV_3185 x66, DEV_3184 x151              (UHD 600 / 605)
  只是 inf 的 [IntelGfx.NTamd64.6.3] 节里没有列出这些 ID。

动作:
  1. 复制 extracted -> UHD600_610_Win8.1_x64
  2. 在 [IntelGfx.NTamd64.6.3] 追加 8 代核显 / Gemini Lake 条目, 指向 iSKLD_w81
  3. [Strings] 补设备描述
"""
import os, shutil, sys, re

BASE = r"C:\Users\Administrator\WorkBuddy\2026-12-05-00-16-49\Win81_Project\06_UHD600_610"
SRC = os.path.join(BASE, "extracted")
DST = os.path.join(BASE, "UHD600_610_Win8.1_x64")
INF = os.path.join(DST, "Graphics", "igdlh64.inf")

DEVICES = [
    ("3E90", "iUHD610", "Intel(R) UHD Graphics 610"),
    ("3E93", "iUHD610", "Intel(R) UHD Graphics 610"),
    ("3EA1", "iUHD610", "Intel(R) UHD Graphics 610"),
    ("3E91", "iUHD630", "Intel(R) UHD Graphics 630"),
    ("3E92", "iUHD630", "Intel(R) UHD Graphics 630"),
    ("3184", "iUHD605", "Intel(R) UHD Graphics 605"),
    ("3185", "iUHD600", "Intel(R) UHD Graphics 600"),
]

print("[1/4] 复制 ...")
if os.path.exists(DST):
    shutil.rmtree(DST)
shutil.copytree(SRC, DST)
print("      ->", DST)

raw = open(INF, "rb").read()
enc = "utf-16"
t = raw.decode(enc, errors="ignore")
nl = "\r\n" if "\r\n" in t else "\n"
lines = t.split(nl)

# ---- 找 [IntelGfx.NTamd64.6.3] ----
target = "[intelgfx.ntamd64.6.3]"
try:
    s = next(i for i, l in enumerate(lines) if l.strip().lower() == target)
except StopIteration:
    sys.exit("找不到 [IntelGfx.NTamd64.6.3] 节")

e = s + 1
while e < len(lines) and not (lines[e].strip().startswith("[") and lines[e].strip().endswith("]")):
    e += 1

add = ["", "; --- Added for Windows 8.1: Coffee Lake UHD 610/630 & Gemini Lake UHD 600/605 ---"]
for dev, key, _ in DEVICES:
    add.append("%%%s%% = iSKLD_w81, PCI\\VEN_8086&DEV_%s" % (key, dev))
# 避免重复
existing = "\n".join(lines[s:e])
add = [x for x in add if ("DEV_" + x.split("DEV_")[-1]) not in existing]

lines = lines[:e] + add + lines[e:]
print("[2/4] 6.3 节追加 %d 行" % len(add))

# ---- [Strings] ----
try:
    st = next(i for i, l in enumerate(lines) if l.strip().lower() == "[strings]")
except StopIteration:
    sys.exit("找不到 [Strings]")

# 找 [Strings] 结尾(下一个节)
se = st + 1
while se < len(lines) and not (lines[se].strip().startswith("[") and lines[se].strip().endswith("]")):
    se += 1

strings_block = "\n".join(lines[st:se])
add_s = []
seen = set()
for _, key, desc in DEVICES:
    if key in seen:
        continue
    seen.add(key)
    if ("%s" % key) in strings_block and re.search(r"^\s*%s\s*=" % re.escape(key), strings_block, re.M):
        continue
    add_s.append('%s = "%s"' % (key, desc))

lines = lines[:se] + add_s + lines[se:]
print("[3/4] [Strings] 追加 %d 行" % len(add_s))

open(INF, "wb").write(nl.join(lines).encode(enc))
print("[4/4] 写回完成")

# ---- 验证 ----
chk = open(INF, "rb").read().decode(enc, errors="ignore").splitlines()
s2 = next(i for i, l in enumerate(chk) if l.strip().lower() == target)
e2 = s2 + 1
while e2 < len(chk) and not (chk[e2].strip().startswith("[") and chk[e2].strip().endswith("]")):
    e2 += 1
print("\n验证 [IntelGfx.NTamd64.6.3] 中新增条目:")
for l in chk[s2:e2]:
    if any(d[0] in l for d in DEVICES):
        print("   ", l.strip())
