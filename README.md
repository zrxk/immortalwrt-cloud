# immortalwrt-cloud

[![Build ImmortalWrt](https://github.com/zrxk/immortalwrt-cloud/actions/workflows/build.yml/badge.svg)](https://github.com/zrxk/immortalwrt-cloud/actions/workflows/build.yml)

在 GitHub Actions 上云编译 **ImmortalWrt x86_64** 固件（目标 `x86/64`，设备 `generic`），
基于 [`immortalwrt/immortalwrt`](https://github.com/immortalwrt/immortalwrt) `v25.12.0`，
使用本项目 `configs/base.config` 中的全量配置。

## 下载

最新固件：[**Release v25.12.0-cloud**](https://github.com/zrxk/immortalwrt-cloud/releases/tag/v25.12.0-cloud)（2026-12-24 构建，Actions run [#41](https://github.com/zrxk/immortalwrt-cloud/actions/runs/51545367810)，约 2h12m，已启用 host 缓存）

- `immortalwrt-x86-64-generic-squashfs-combined-efi.img.gz` —— **UEFI 启动，推荐**
- `immortalwrt-x86-64-generic-squashfs-combined-efi.vmdk` —— **VMware 虚拟机磁盘**
- `immortalwrt-x86-64-generic-squashfs-rootfs.img.gz` —— 仅根分区
- `immortalwrt-x86-64.manifest`、`SHA256SUMS`、`config.buildinfo`、`feeds.buildinfo`

也可以在 Actions 最近一次成功运行的 **Artifacts** 中下载（保留 20 天）。

## 已验证内容

在最终镜像（run #44）中解包逐项核对：

- 默认 LAN IP = `192.168.1.2`（`/bin/config_generate`）
- 默认主题 Argon（`/etc/uci-defaults/99-set-argon-theme` + `/www/luci-static/argon`）
- Argon 默认登录背景为 `bg1.webp`（`/www/luci-static/argon/img/bg1.webp`，sha256 与 `overrides/` 中文件一致；
  登录模板 `sysauth.ut` 已改为引用 `img/bg1.webp`）
- passwall 状态页 8 张、passwall2 状态页 4 张，全部为 256×256 PNG；且**与 `assets/` 中的图标 sha256 完全一致**
  （替换 assets 后重新构建即生效）
- passwall 中文连接名：AliCloud / Google / GitHub / YouTube
- vlmcsd 简体与繁体均为 `KMS Server`（`vlmcsd.zh-cn.lmo` / `vlmcsd.zh-tw.lmo`）
- argon-config 菜单为「主题设置」；daede 菜单标题为 Daed
- quickfile 1.0.16：`/usr/bin/quickfile`、`/etc/init.d/quickfile`、`/etc/nginx/conf.d/quickfile.locations`
- `tuic-client 2.5.0`（`--version` 实测）与 `shadowsocks-rust-sslocal 1.25.0` 已安装（预编译）
- **Lucky 3.8.1**：apk 数据库 `lucky V:3.8.1-r1`，官方核心 + init + `/etc/config/lucky` 齐全
- luci-app-ssr-plus 状态栏：`img`（12）、`flags`（256），htm 使用 `.png` 国旗；包含
  `.status-bar.dark` 与按页面背景亮度切换的脚本（兼容 Argon `dark.css`）
- Release 由构建自动更新（`Publish to GitHub Release`），资产 SHA256SUMS 与构建完全一致
- VMDK 为合法 VMware 磁盘（文件头 `KDMV`）

---

## 已内置的定制

| 需求 | 实现位置 |
| --- | --- |
| 使用 `src-git smpackage https://github.com/kenzok8/small-package` | `scripts/prepare.sh` 在 `feeds.conf.default` 追加 |
| 默认 LAN IP `192.168.1.1` → `192.168.1.2` | `scripts/patch-source.py` 修改 `base-files` 的 `config_generate` |
| 默认主题 Argon | `luci-light` / `luci-nginx` 集合依赖改为 `luci-theme-argon`；`files/etc/uci-defaults/99-set-argon-theme` 首次启动强制 |
| Argon 默认背景 `bg1.webp` | `overrides/smpackage/luci-theme-argon/htdocs/luci-static/argon/img/bg1.webp`；`scripts/prepare.sh` 覆盖 luci/smpackage 两个 Argon 主题，并把登录模板 `sysauth.ut` 的 `img/bg1.jpg` 改为 `img/bg1.webp` |
| 你的 config | `configs/base.config`（全量 332 KB，可直接改） |
| `luci-app-adguardhome` 指定 `sirpdboy` 源 | `scripts/prepare.sh` 克隆该仓库并删除官方 luci feed 中的同名包 |
| quickfile（Rust 后端 + LuCI 前端） | small-package 的 `luci-app-quickfile` + `quickfile`；rust host 用系统 LLVM 21 编译，nginx 站点由 `files/etc/uci-defaults/99-fix-nginx-quickfile` 配置 |
| luci-app-ssr-plus 状态栏图片（flags / site icons） | `overrides/smpackage/luci-app-ssr-plus/{img,flags,luasrc}`（flag 改为 `.png`；背景/文字使用 Argon 主题变量，自适应深浅色） |
| Lucky 3.8.1（官方预编译） | `packages/lucky`（官方 ipk 以 Release 资产 `lucky-3.8.1` 托管，覆盖 small-package 的 3.5.0 旧核心） |
| honk / dae / daed / luci-app-daede / luci-app-honk | 全部使用 small-package 源（不额外克隆第三方 dae 仓库） |
| `luci-app-passwall` 8 个连通性 logo（自制 256×256 PNG） | `assets/passwall/` 在构建时按固定顺序自动嵌入 `overrides/luci/.../passwall/global/status.htm` |
| `luci-app-passwall2` 4 个 logo（自制 256×256 PNG） | `assets/passwall2/` 在构建时自动嵌入 `overrides/smpackage/.../passwall2/global/status.htm` |
| passwall 中文：阿里连接→AliCloud、谷歌连接→Google、GitHub 连接→GitHub、YouTube 连接→YouTube | `scripts/patch-source.py`（`po/zh_Hans/passwall.po`、`po/zh-cn/passwall.po`） |
| argon-config：Argon 主题设置→主题设置 | `scripts/patch-source.py` |
| vlmcsd：Vlmcsd KMS 服务器/伺服器→KMS Server（简繁） | `scripts/patch-source.py` |
| 额外：daed / daede 菜单标题统一为 Daed | `scripts/patch-source.py` |

`assets/passwall/`、`assets/passwall2/` 是这 12 张 256×256 PNG 的唯一来源：
`scripts/prepare.sh` 在构建时按固定顺序调用 `scripts/embed-logos.py` 重新嵌入到
对应的 `status.htm`，所以**替换 assets 里的图片后直接重新构建即可生效**，
不需要手动改 htm 或执行脚本。

顺序：`assets/passwall` = tcp, udp, dns, haproxy, alicloud, google, github, youtube；
`assets/passwall2` = node, baidu, google, github。

---

## 触发构建

1. **推送触发**：修改 `configs/`、`files/`、`overrides/`、`scripts/` 后推送到 `main`。
2. **手动触发**：Actions → *Build ImmortalWrt* → **Run workflow**，可填：
   - `source_ref`：源码 tag/分支，默认 `v25.12.0`
   - `extra_packages`：本次额外启用的包，空格或逗号分隔，例如
     `luci-app-openclash luci-app-mosdns`
   - `upload_packages`：是否附带全部 ipk/apk 安装包

单次全量构建约 **3~5 小时**（GitHub 免费 runner 上限 6 小时），
工作流会先清理磁盘（约 30 GB 可用）再编译。

---

## 自选 small-package 插件（三种方式）

**A. 持久化清单（推荐）**：编辑 `configs/packages.txt`，一行一个包名：

```text
luci-app-openclash
luci-app-mosdns
-luci-app-socat        # 前缀 - 表示强制关闭
```

提交后自动触发构建。包名对应 `feeds/smpackage` 中的目录名即可。

**B. 一次性追加**：Run workflow 时在 `extra_packages` 里填写，不写回仓库。

**C. 本地 menuconfig**（WSL / Linux，需已装编译依赖）：

```bash
bash scripts/menuconfig.sh     # 拉源码+feeds → menuconfig → 自动写回 configs/base.config
git diff configs/base.config
git add configs/base.config && git commit -m 'config: update' && git push
```

> `configs/base.config` 是全量 `.config`，menuconfig 改完整个文件都会被覆盖更新；
> 构建时 `make defconfig` 会自动裁掉当前源码中不存在的包，不会导致失败。

---

## 目录结构

```text
.
├── .github/workflows/build.yml   # 云编译流水线
├── configs/
│   ├── base.config               # 全量 .config（你的配置）
│   └── packages.txt              # 追加/关闭插件清单
├── files/                        # rootfs 覆盖层（dae geo 数据、nginx 站点修复、argon 默认主题）
├── overrides/                    # 直接覆盖 feeds 中的文件（passwall 状态页）
├── assets/                       # 12 张自制 256×256 logo 原图
└── scripts/
    ├── prepare.sh                # 拉源码、feeds、第三方插件、应用定制
    ├── apply-config.sh           # 生成 .config 并校验关键包
    ├── patch-source.py           # IP / 主题 / 翻译等文本定制
    ├── collect.sh                # 收集镜像与清单
    ├── menuconfig.sh             # 本地自选插件并回写配置
    ├── embed-logos.py            # 把 assets 重新嵌入 status.htm
    ├── free-disk.sh              # runner 磁盘清理
    └── install-deps.sh           # 编译依赖
```

---

## 说明

- `kenzok8/small-package` 跟随上游 `main`，上游变动可能导致个别插件编译失败；
  失败时在 Actions 日志中搜索 `ERROR:`，或在 `configs/packages.txt` 中用 `-包名` 临时关闭。
- adguardhome 固定使用 `sirpdboy/luci-app-adguardhome`，官方 luci feed 中的同名包会在构建时删除。
- rust host 使用**系统 LLVM 21**：`scripts/install-deps.sh` 安装 `llvm-21-dev`，
  `scripts/patch-source.py` 把 rust 包改为 `llvm.download-ci-llvm=false` +
  `target.<host>.llvm-config=/usr/bin/llvm-config-21`。`quickfile` 仍从 Rust 源码构建。
- `tuic-client`、`shadowsocks-rust` 改用 small-package 的**预编译包**
  （tuic 2.5.0 / ss-rust 1.25.0），不再从源码编译，避免 crates.io 解析与网络抖动导致失败。
- small-package 的 `lucky` 固定 3.5.0，而 init 已是 3.8.x 配置格式；本仓库改用
  **Lucky 官方 3.8.1 预编译包**（`packages/lucky`），并从本仓库 Release `lucky-3.8.1`
  下载（lucky666.cn 对 CI 下载不稳定），避免旧核心导致的
  “Cannot safely read base configuration” 提示。
- `CONFIG_VMDK_IMAGES=y` 会额外生成 VMware `.vmdk`，由 `scripts/collect.sh` 一并上传。
- 每次构建成功后会自动把产物上传到 Release `v25.12.0-cloud`（`contents: write`），
  同时仍保留 Actions Artifacts（20 天）。
- 为避免 GitHub 单 job 6 小时上限导致超时，构建会缓存 host 工具/工具链/rust host：
  `staging_dir/host`、`staging_dir/toolchain-*`、`build_dir/.../host/rustc-1.94.0-src`。
  缓存 key 与 `scripts/**`、`configs/base.config`、`build.yml` 的哈希绑定；首次或修改这些文件后，
  先手动运行一次 **SeedHostCache** 工作流生成缓存，之后的 Build 约 2 小时即可完成。
- ssr-plus 状态栏除了使用 Argon 变量，还会用脚本按页面实际背景亮度添加 `.dark` 类，
  兼容 Argon 的 `dark.css`（该主题深色模式不重定义 CSS 变量）与系统深色模式。
- 已启用 `zh_Hant` 语言，`luci-i18n-vlmcsd-zh-tw` 会随镜像安装，繁体界面同样显示 `KMS Server`。
- 仓库不包含任何 token/密钥；Actions 使用默认 `GITHUB_TOKEN` 仅上传 artifact 与 Release。
