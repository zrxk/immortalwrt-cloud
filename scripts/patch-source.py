#!/usr/bin/env python3
"""对 ImmortalWrt 源码树 / feeds 做文本级定制。

用法: python3 scripts/patch-source.py <源码根目录>

所有定制都在构建前完成，因此反映到最终固件中：
  * 默认 LAN IP 192.168.1.1 -> 192.168.1.2
  * luci-light / luci-nginx 集合默认主题 bootstrap -> argon
  * passwall / passwall2 中文连接名称改为英文品牌名
  * argon-config、vlmcsd 菜单翻译
  * daed / daede 菜单标题
"""

import pathlib
import re
import sys

ROOT = pathlib.Path(sys.argv[1]).resolve()
WARNINGS = []


def fail(msg: str) -> None:
    print(f"\033[1;31mERROR: {msg}\033[0m", file=sys.stderr)
    raise SystemExit(1)


def warn(msg: str) -> None:
    WARNINGS.append(msg)
    print(f"\033[1;33mWARN: {msg}\033[0m")


def read(path: pathlib.Path) -> str:
    return path.read_text(encoding="utf-8", errors="surrogateescape")


def write(path: pathlib.Path, text: str) -> None:
    path.write_text(text, encoding="utf-8", errors="surrogateescape")


def patch_text(rel: str, old: str, new: str, label: str, required: bool = True) -> None:
    path = ROOT / rel
    if not path.is_file():
        if required:
            fail(f"{rel} 不存在")
        warn(f"{rel} 不存在，跳过：{label}")
        return
    text = read(path)
    if old not in text:
        if required:
            fail(f"{rel} 中找不到 {old!r}（{label}）")
        warn(f"{rel} 中找不到 {old!r}，跳过：{label}")
        return
    write(path, text.replace(old, new, 1))
    print(f"  patched  {rel}  [{label}]")


def set_msgstr(rel: str, msgid: str, msgstr: str, required: bool = True) -> None:
    """把 po 文件中 msgid 对应的 msgstr 改成指定值。"""
    path = ROOT / rel
    if not path.is_file():
        if required:
            fail(f"{rel} 不存在")
        warn(f"{rel} 不存在，跳过翻译 {msgid!r}")
        return
    text = read(path)
    pattern = re.compile(r'(msgid "' + re.escape(msgid) + r'"\n)msgstr "(?:[^"\\]|\\.)*"')
    match = pattern.search(text)
    if not match:
        if required:
            fail(f"{rel} 中找不到 msgid {msgid!r}")
        warn(f"{rel} 中找不到 msgid {msgid!r}，跳过")
        return
    replacement = match.group(1) + f'msgstr "{msgstr}"'
    write(path, text[: match.start()] + replacement + text[match.end():])
    print(f'  translated  {rel}  "{msgid}" -> "{msgstr}"')


def main() -> None:
    print("==> 定制源码与 feeds")

    # 1. 默认 LAN IP（幂等：已改过则跳过）
    cfg_rel = "package/base-files/files/bin/config_generate"
    cfg_path = ROOT / cfg_rel
    if not cfg_path.is_file():
        fail(f"{cfg_rel} 不存在")
    cfg = read(cfg_path)
    old_lan = 'lan) ipad=${ipaddr:-"192.168.1.1"} ;;'
    new_lan = 'lan) ipad=${ipaddr:-"192.168.1.2"} ;;'
    if new_lan in cfg:
        print(f"  skip     {cfg_rel}  [LAN 已是 192.168.1.2]")
    elif old_lan in cfg:
        write(cfg_path, cfg.replace(old_lan, new_lan, 1))
        print(f"  patched  {cfg_rel}  [LAN 192.168.1.1 -> 192.168.1.2]")
    else:
        fail(f"{cfg_rel} 中找不到默认 LAN IP 定义")

    # 1.5 rust host：改用系统 LLVM 21（rust-lang CI LLVM 产物已过期 404）
    rust_mk = ROOT / "feeds/packages/lang/rust/Makefile"
    if not rust_mk.is_file():
        warn("feeds/packages/lang/rust/Makefile 不存在，跳过 rust LLVM 补丁")
    else:
        rust_text = read(rust_mk)
        if "--set=llvm.download-ci-llvm=false" in rust_text:
            print("  skip     feeds/packages/lang/rust/Makefile  [已使用系统 LLVM]")
        elif "--set=llvm.download-ci-llvm=true \\" in rust_text:
            rust_text = rust_text.replace(
                "--set=llvm.download-ci-llvm=true \\",
                "--set=llvm.download-ci-llvm=false \\\n"
                "\t--set=target.$(RUSTC_HOST_ARCH).llvm-config=/usr/bin/llvm-config-21 \\\n"
                "\t--set=llvm.link-shared=true \\",
                1,
            )
            write(rust_mk, rust_text)
            print("  patched  feeds/packages/lang/rust/Makefile  [系统 LLVM 21]")
        else:
            warn("rust Makefile 中找不到 download-ci-llvm 配置")

    # 2. 集合包默认主题：bootstrap -> argon（否则会被依赖拉回 bootstrap）
    for collection in ("luci-light", "luci-nginx"):
        patch_text(
            f"feeds/luci/collections/{collection}/Makefile",
            "+luci-theme-bootstrap",
            "+luci-theme-argon",
            f"{collection} 默认主题 argon",
            required=False,
        )
        patch_text(
            f"feeds/luci/collections/{collection}/Makefile",
            "default Bootstrap theme",
            "default Argon theme",
            f"{collection} 描述改为 Argon",
            required=False,
        )

    # 3. passwall 连接名称（8 个 logo 的 4 个连通性检测项）
    passwall_pairs = [
        ("AliCloud Conn.", "AliCloud"),
        ("Google Conn.", "Google"),
        ("GitHub Conn.", "GitHub"),
        ("YouTube Conn.", "YouTube"),
    ]
    passwall_pos = (
        "feeds/luci/applications/luci-app-passwall/po/zh_Hans/passwall.po",
        "feeds/smpackage/luci-app-passwall/po/zh_Hans/passwall.po",
        "feeds/smpackage/luci-app-passwall/po/zh-cn/passwall.po",
    )
    for index, rel in enumerate(passwall_pos):
        for msgid, msgstr in passwall_pairs:
            set_msgstr(rel, msgid, msgstr, required=(index == 0))

    # 4. argon-config 菜单
    for rel, required in (
        ("feeds/luci/applications/luci-app-argon-config/po/zh_Hans/argon-config.po", True),
        ("feeds/smpackage/luci-app-argone-config/po/zh_Hans/argone-config.po", False),
    ):
        set_msgstr(rel, "Argon Config", "主题设置", required=required)

    # 5. vlmcsd 菜单（简繁）
    for rel, required in (
        ("feeds/luci/applications/luci-app-vlmcsd/po/zh_Hans/vlmcsd.po", True),
        ("feeds/luci/applications/luci-app-vlmcsd/po/zh_Hant/vlmcsd.po", True),
        ("feeds/smpackage/other/lean/luci-app-vlmcsd/po/zh_Hans/vlmcsd.po", False),
        ("feeds/smpackage/other/lean/luci-app-vlmcsd/po/zh_Hant/vlmcsd.po", False),
    ):
        set_msgstr(rel, "Vlmcsd KMS Server", "KMS Server", required=required)

    # 6. daed / daede 菜单标题（与本机定制保持一致）
    set_msgstr(
        "feeds/luci/applications/luci-app-daed/po/zh_Hans/daed.po",
        "daed",
        "Daed",
        required=False,
    )
    deade_menu = "feeds/smpackage/luci-app-daede/root/usr/share/luci/menu.d/luci-app-daede.json"
    deade_path = ROOT / deade_menu
    if deade_path.is_file():
        content = read(deade_path)
        if '"title": "Daed"' in content:
            print(f"  skip     {deade_menu}  [菜单标题已是 Daed]")
        elif '"title": "daede"' in content:
            write(deade_path, content.replace('"title": "daede"', '"title": "Daed"', 1))
            print(f"  patched  {deade_menu}  [daede 菜单标题]")
        else:
            warn(f"{deade_menu} 中找不到 daede 标题，跳过")
    else:
        warn(f"{deade_menu} 不存在，跳过")

    if WARNINGS:
        print(f"\n完成，但有 {len(WARNINGS)} 条警告（不影响构建）。")
    else:
        print("\n全部定制已应用。")


if __name__ == "__main__":
    main()
