#!/usr/bin/env python3
"""把 assets/ 下的 PNG 重新嵌入 passwall 的 status.htm（按指定顺序一一对应）。

用法:
    python3 scripts/embed-logos.py <status.htm> <assets_dir> [order]

order 为逗号分隔的图片名（不含 .png），例如:
    tcp,udp,dns,haproxy,alicloud,google,github,youtube
不传则按文件名排序。

云编译会在 prepare 阶段自动执行本脚本，因此替换 assets/ 下的图标后
重新构建即可生效，无需手动改 status.htm。
"""
import base64
import pathlib
import re
import sys

IMG_RE = re.compile(rb'(<img[^>]*?src=["\']data:image/png;base64,)([A-Za-z0-9+/=]+)(["\'])')


def main() -> None:
    if len(sys.argv) not in (3, 4):
        raise SystemExit(__doc__)
    html_path = pathlib.Path(sys.argv[1])
    assets_dir = pathlib.Path(sys.argv[2])

    if len(sys.argv) == 4:
        names = [n.strip() for n in sys.argv[3].split(",") if n.strip()]
        images = [assets_dir / f"{n}.png" for n in names]
        missing = [str(p) for p in images if not p.is_file()]
        if missing:
            raise SystemExit(f"缺少图标：{', '.join(missing)}")
    else:
        images = sorted(assets_dir.glob("*.png"))

    if not images:
        raise SystemExit(f"没有找到 PNG：{assets_dir}")

    data = html_path.read_bytes()
    matches = list(IMG_RE.finditer(data))
    if len(matches) != len(images):
        raise SystemExit(
            f"{html_path} 中图片数量 {len(matches)} 与 assets 数量 {len(images)} 不一致"
        )

    out = bytearray()
    last = 0
    for index, (match, image) in enumerate(zip(matches, images), 1):
        raw = image.read_bytes()
        if raw[:8] != b"\x89PNG\r\n\x1a\n":
            raise SystemExit(f"不是 PNG：{image}")
        out += data[last:match.start()]
        out += match.group(1) + base64.b64encode(raw) + match.group(3)
        last = match.end()
        print(f"  {image.name} -> 第 {index} 个 <img>")
    out += data[last:]
    html_path.write_bytes(bytes(out))
    print(f"已更新 {html_path}")


if __name__ == "__main__":
    main()
