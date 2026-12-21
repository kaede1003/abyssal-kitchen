# Steamworks SDK v1.65 接入与双模式打包说明

## 1. 当前接入状态（App ID 暂留空）

本项目已通过原生 C GDExtension（[`native/steamworks/abyssal_steam.c`](../../native/steamworks/abyssal_steam.c) → `game/addons/abyssal_steam/`）接入 **Valve Steamworks SDK v1.65**，内置 Windows x64（`steam_api64.dll` + `abyssal_steam.windows.x86_64.dll`）与 Linux x64（`libsteam_api.so` + `libabyssal_steam.linux.x86_64.so`）二进制，并由自动加载单例 [`game/core/steam.gd`](../../game/core/steam.gd) 驱动。

当前 [`game/steam/steam_config.json`](../../game/steam/steam_config.json) 中 `"app_id": ""` 暂留空：
- 未填写 App ID 时游戏以安全待机模式运行（零崩溃、零弹窗，完全可离线测试）。
- **测试期间免重编快速接入**：在 **Dev 模式**下，只需在 `AbyssalKitchen.exe` 同级目录放置 `steam_appid.txt`（内容为测试用 `480` 或正式 App ID）即可直接连接本地 Steam 客户端进行测试。

## 2. 拿到正式 Steam App ID 后的激活步骤

1. 打开 [`game/steam/steam_config.json`](../../game/steam/steam_config.json)，填入正式数字 ID：
   ```json
   "app_id": "你的正式AppID"
   ```
2. 在 Steamworks Partner 后台配置以下 **15 个成就 API Name** 与 **7 个统计 API Name**（详见下表）。
3. 在 Steamworks Partner → 应用程序 → Steam 云（Steam Cloud）中开启云存储（配额建议 ≥ 50 MB，文件数 ≥ 16），游戏会自动通过 `ISteamRemoteStorage` 同步 `voyage-1.sav` ~ `voyage-3.sav` 与 `settings.cfg`。
4. 将 [`docs/steam/steam_rich_presence_vdf.txt`](steam_rich_presence_vdf.txt) 上传至 Steamworks Partner → 社区 → 丰富状态（Rich Presence）本地化配置。

## 3. 已完整接入的 Steamworks 能力清单

| 模块 | 接入位置 | 说明 |
| --- | --- | --- |
| 初始化与 DRM 保护 | `game/core/steam.gd` | 使用 `SteamAPI_InitFlat`；**Shipping 包**自动调用 `SteamAPI_RestartAppIfNecessary`，**Dev 包**默认跳过以方便本地双击测试 |
| 成就系统（15 项） | `game/core/game.gd` | 解锁实时写入 `SetAchievement` + `StoreStats`；读档自动补同步离线成就；`constellation`（100 客）与 `deep`（40 米）支持分段进度提示 |
| 统计系统（7 项） | `game/core/game.gd` | 自动节流同步下潜次数、招待客数、最深深度、击杀数、营业收入、营业夜数、保安平息次数 |
| Steam 云存档 | `game/core/storage.gd` / `game.gd` | 启动时按时间戳拉取更新且校验合法的云端存档；保存与设置写入自动镜像至 `ISteamRemoteStorage` |
| Steam 覆盖层自动暂停 | `game/main.gd` | 监听 `GameOverlayActivated_t`（ManualDispatch），打开覆盖层时自动暂停并即时存档，关闭时无感恢复 |
| Steam 丰富状态（Rich Presence） | `game/core/steam.gd` | 随主菜单、地表营地、深渊下潜、餐馆晚市、星图航行动态更新好友列表状态 |
| Steam 游戏录制时间轴（Timeline） | `game/core/steam.gd` | 原生 SDK 1.65 `ISteamTimeline`，区分菜单/营地/游玩模式并在解锁成就、船体修复、击败古门守卫、重燃启航时自动打点 |
| Steam 语言自动匹配 | `game/i18n/locale.gd` | 首次启动无本地语言配置时自动读取 `GetCurrentGameLanguage()` 匹配 10 种游戏语言 |
| DLC / 截图 / 覆盖层入口 | `game/core/steam.gd` / `game/ui/menu.gd` | 设置页显示 Steam 状态与“Steam 成就”快捷入口；预留 `dlc_packs` DLC ID 映射 |

### 成就与统计 API Name 对照表

- **成就（15）**：`ACH_FIRST_DIVE`, `ACH_FIRST_MEAL`, `ACH_CLONE`, `ACH_RECOVER`, `ACH_RELIC`, `ACH_DEEP_40M`, `ACH_PERFECT_NIGHT`, `ACH_SECURITY`, `ACH_ALIEN_GUEST`, `ACH_QUEST`, `ACH_ARTISAN`, `ACH_GATE_BOSS`, `ACH_STORY_CLEAR`, `ACH_TRAVELER`, `ACH_CONSTELLATION_100`
- **整型统计（7）**：`STAT_DIVES`, `STAT_GUESTS_SERVED`, `STAT_DEEPEST_M`, `STAT_KILLS`, `STAT_CREDITS_EARNED`, `STAT_NIGHTS`, `STAT_GUARD_INTERVENTIONS`

## 4. Dev 包与商店 Shipping 包导出命令

### Dev 测试包（默认模式：保留录像舱与 `Replays/`，允许本地直启测试）
```bash
GODOT=/path/to/godot BUILD_DIR=build bash tools/export.sh Windows
python3 tools/package.py --stage build --out artifacts --only desktop --platform Windows --replay path/to/Replays
```

### Steam 商店 Shipping 包（**彻底剔除全部录像代码、UI 与资源，零残留**）
```bash
GODOT=/path/to/godot BUILD_DIR=build-shipping bash tools/export.sh --shipping Windows
python3 tools/package.py --shipping --stage build-shipping --out artifacts-shipping --only desktop --platform Windows
```

Shipping 导出流程会自动执行 [`tools/strip_shipping.py`](../../tools/strip_shipping.py) 与 [`tools/check_exports.py`](../../tools/check_exports.py) `--shipping` 审计：
- 彻底删除 `game/replay/` 目录、`game/i18n/reels.json` 与 `shell.json` 中全部录像词条；
- 从所有脚本中剥离全部 `# DEV_REPLAY_BEGIN ... # DEV_REPLAY_END` 与 `# DEV_REPLAY` 代码块；
- 扫描导出后的 `.pck` 字节码与文件列表，强制校验零录像代码残留、无 `steam_appid.txt`、无 `Replays/` 且包含完整的 `steam_api64.dll` 与 `abyssal_steam.windows.x86_64.dll`。
