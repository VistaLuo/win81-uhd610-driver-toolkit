# Win8.1 核显驱动攻坚：Dell Vostro 3470 / Intel UHD Graphics 610

> 把一台 Dell Vostro 3470（i3-8100 / G5400 平台，Intel UHD 610）上的 Windows 8.1 从「核显错误码 43 + 5 个芯片组黄色感叹号」修到「全机零错误设备」的完整实战记录、脚本与驱动包。

## 战果（实测）

| 项目 | 修复前 | 修复后 |
|---|---|---|
| 显示适配器 | Microsoft 基本显示适配器 / 错误码 43 | **Intel(R) UHD Graphics 610**，驱动 21.20.16.5068，`Status=OK`，`ConfigManagerErrorCode=0`，1360x768@60Hz |
| 芯片组 5 个设备 | 错误码 28（未知设备） | 全部 err=0 |
| USB 读卡器 | 错误码 28 | Realtek USB 2.0 Card Reader，err=0 |
| 整机 PnP 异常设备数 | 6+ | **0** |

## 根因

- 直接魔改 Intel 15.45.5174（Win10 内核 `igdkmd64.sys`）的 INF 加 `NTamd64.6.3` 节，虽然能把设备名改成 UHD 610、也能 `UpdateDriverForPlugAndPlayDevicesW` 强行绑定，但 **Win10 的 KMD 二进制在 Win8.1 内核上起不来**，永远 `CM_PROB_FAILED_START = 43`。补服务、改 INF 都没用。
- 正解：换用 **SMXDIY 21.20.16.5068**（`UHD630_Win7_x64_WIN8.1_x64_5068_RC_1.2`，2019-04-01，支持 6~9 代核显 + Win7/8/8.1 x64，WHQL 签名，`igdlh64CFL.inf` + `igdkmd64CFL.sys`），用 `newdev.dll` 的 `UpdateDriverForPlugAndPlayDevicesW` 安装。
- 两个坑：① 必须带上**完整 Graphics 目录**（按 INF 精简最小文件集会报 `0xE000024B`）；② 需要先导入驱动包的证书链（虽然 WHQL 签名为 Valid，但证书链未被信任时需要导入）。

## 使用步骤（目标机 Win8.1 x64）

1. 确认已关闭 Secure Boot 并开启测试模式：`bcdedit /set {default} testsigning on`
2. 解压 `cfl_pkg.zip` 到 `C:\GfxCFL`，运行 `scripts/install_cfl2.ps1`（管理员 PowerShell）。
3. 解压 `chipset_w81.zip` 到 `C:\ChipsetW81`，运行 `scripts/install_chipset.ps1`。
4. （可选）读卡器：解压 `crw_forced_pkg.zip`，运行 `scripts/install_crw.ps1`。
5. 运行 `scripts/hunter2_final.ps1` 复核：显卡 `Status=OK / err=0`、全部 PnP 错误设备 = 0。

> 注意：不要回装 15.45.5174 / oem1.inf，否则错误码 43 会复发。

## 目录

```
docs/驱动攻坚报告.md    完整攻坚报告（根因分析、排障过程、验证数据）
scripts/                 安装/验证脚本（PowerShell）
  install_cfl2.ps1       21.20.16.5068 核显驱动安装（成功方案）
  install_chipset.ps1    5 个芯片组设备（DriverPack FORCED WHQL INF）
  install_crw.ps1        Realtek USB 读卡器
  hunter2_final.ps1      最终全量验证
  install_cfl.ps1        早期尝试（失败记录，供参考）
  mod_inf_63.py / make_mod.py / analyze_igpu.py / disasm_entry.py  早期 INF 魔改与逆向脚本
packages/                小驱动包（芯片组 / 读卡器 / MEI / 魔改 INF 样本）
```

大驱动包（`cfl_pkg.zip` 267MB、`uhd610_g5400_win7.rar` 177MB）放在本仓库的 **Releases** 页面。

## 环境说明

- 目标机：Dell Vostro 3470，Win8.1 x64 (6.3.9600)，UEFI，Secure Boot 关闭，测试模式开启
- 驱动来源：SMXDIY 改版驱动（6~9 代核显 Win7/8/8.1）、DriverPack FORCED WHQL 芯片组/读卡器 INF

## 免责声明

仅供学习与老硬件维护使用。驱动来自第三方改版（SMXDIY），请自行评估风险。
