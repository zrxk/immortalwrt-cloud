#!/usr/bin/env python3
"""把 assets/ 下的 PNG 重新嵌入 passwall 的 status.htm（按出现顺序一一对应）。

用法:
    python3 scripts/embed-logos.py overrides/luci/.../status.htm assets/passwall
    python3 scripts/embed-logos.py overrides/smpackage/.../status.htm assets/passwall2

替换后建议重新提交 status.htm，云编译会直接覆盖到 feeds。
"""
import base64
import pathlib
import re
import sys

IMG_RE = re.compile(rb'(<img[^>]*?src=["\']data:image/png;base64,)([A-Za-z0-9+/=]+)(["\'])')


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    html_path = pathlib.Path(sys.argv[1])
    assets_dir = pathlib.Path(sys.argv[2])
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
    for match, image in zip(matches, images):
        raw = image.read_bytes()
        if raw[:8] != b"\x89PNG\r\n\x1a\n":
            raise SystemExit(f"不是 PNG：{image}")
        out += data[last:match.start()]
        out += match.group(1) + base64.b64encode(raw) + match.group(3)
        last = match.end()
        print(f"  {image.name} -> {match.start()}")
    out += data[last:]
    html_path.write_bytes(bytes(out))
    print(f"已更新 {html_path}")


if __name__ == "__main__":
    main()
