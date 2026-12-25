import pefile, sys, os, re

base = r"C:\Windows\System32\DriverStore\FileRepository\iigd_dch.inf_amd64_c3c81e1cd1fca1b6"
targets = {
    "KMD (kernel mode driver)": os.path.join(base, "igdkmdn64.sys"),
    "UMD Xe-LP (user mode, Gen12)": os.path.join(base, "igd12um64xel.dll"),
    "UMD legacy (igd10um)": os.path.join(base, "igd10um64xe.dll"),
}

# WDDM-version landmark exports on dxgkrnl (introduced at specific WDDM levels)
LANDMARKS = {
    "DxgkCbSetPowerComponentActive": "WDDM 1.3 (Win8.1) - present",
    "DxgkCbSetPowerComponentIdle": "WDDM 1.3 (Win8.1) - present",
    "DxgkCbAcquirePostDisplayOwnership": "WDDM 1.2 (Win8) - present",
    "DxgkCbAllocateContiguousMemory": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbCreateContextAllocation": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbDestroyContextAllocation": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbGetContextAllocation": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbSetContextAllocation": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbMapContextAllocation": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbCreateNativeFence": "WDDM 2.0 (Win10) - NEW",
    "DxgkCbSignalSyncObject": "WDDM 2.x",
    "DxgkCbEnumHandleChildren": "WDDM 2.0 - NEW",
}

for label, path in targets.items():
    print("=" * 70)
    print(label)
    print("  file :", os.path.basename(path))
    if not os.path.exists(path):
        print("  MISSING"); continue
    print("  size : %.2f MB" % (os.path.getsize(path) / 1048576))
    try:
        pe = pefile.PE(path, fast_load=True)
    except Exception as e:
        print("  parse error:", e); continue
    pe.parse_data_directories(directories=[
        pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_IMPORT']])

    oh = pe.OPTIONAL_HEADER
    print("  --- PE header ---")
    print("  MajorOperatingSystemVersion : %d.%d" % (oh.MajorOperatingSystemVersion, oh.MinorOperatingSystemVersion))
    print("  MajorSubsystemVersion       : %d.%d" % (oh.MajorSubsystemVersion, oh.MinorSubsystemVersion))
    print("  Machine                     : 0x%04X" % pe.FILE_HEADER.Machine)

    print("  --- imports ---")
    dxgk = []
    other_dlls = []
    for entry in getattr(pe, "DIRECTORY_ENTRY_IMPORT", []):
        dll = entry.dll.decode(errors="ignore")
        fns = []
        for imp in entry.imports:
            nm = imp.name.decode(errors="ignore") if imp.name else ("ord_%d" % imp.ordinal)
            fns.append(nm)
        low = dll.lower()
        print("   %-28s %d funcs" % (dll, len(fns)))
        if "dxgkrnl" in low:
            dxgk = fns
        if "ntoskrnl" in low or "wdm" in low:
            other_dlls = fns

    if dxgk:
        print("  --- dxgkrnl.sys imports : %d ---" % len(dxgk))
        hits = []
        for f in dxgk:
            if f in LANDMARKS:
                hits.append((f, LANDMARKS[f]))
        if hits:
            print("  >>> WDDM landmark functions found:")
            for f, note in hits:
                print("      %-42s %s" % (f, note))
        else:
            print("  (no landmark match - dumping all)")
            for f in sorted(dxgk)[:60]:
                print("      " + f)
    else:
        print("  (no dxgkrnl import - user mode component)")

    # platform codename strings
    if label.startswith("KMD"):
        try:
            data = open(path, "rb").read()
            print("  --- platform codenames present in binary ---")
            for tag in [b"ADL", b"ADLS", b"ADLP", b"ADLN", b"RKL", b"TGL", b"DG2", b"XE_LP", b"Gen12"]:
                c = data.count(tag)
                if c:
                    print("      %-8s occurrences: %d" % (tag.decode(), c))
        except Exception as e:
            print("  read err", e)
    pe.close()
print("=" * 70)
