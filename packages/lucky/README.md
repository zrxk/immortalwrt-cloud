# Lucky 3.8.1 官方预编译包（x86_64）

来源：<https://lucky666.cn/release/v3.8.1/ipk/lucky/x86_64/lucky_3.8.1-1_x86_64.ipk>

`scripts/prepare.sh` 会把这个目录复制到构建树的 `package/` 下，从而覆盖
small-package 中 3.5.0 的 `lucky` 包（feed 同名包会被跳过）。

选择官方 ipk 而不是源码/旧 feed 的原因：

- small-package 的 `lucky` 固定 3.5.0，而 init 脚本已经是 3.8.x 的配置格式
  （`admin.toml` / `lucky_base.lkcf`），版本不匹配会出现
  “Cannot safely read base configuration; check its size and permissions” 提示
- 官方 3.8.1 ipk 内自带匹配的 `/usr/bin/lucky`、`/etc/init.d/lucky`、
  `/etc/config/lucky`、`/usr/libexec/lucky-*`，版本与配置格式一致

升级版本时修改 `Makefile` 中的 `PKG_VERSION`、`PKG_SOURCE` 与 `PKG_HASH`
（hash 为官方 ipk 的 sha256）。
