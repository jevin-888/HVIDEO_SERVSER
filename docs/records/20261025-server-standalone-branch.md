# 点歌服务器独立分支

记录日期：2026-10-25。

- 服务器交付分支为 `server`，工作目录为 `D:\HVIDEO\Hvideo_server`。
- 分布式系统仍是 `D:\HVIDEO\Distributed Matrix System`，不参与服务器构建。
- `server-product.env` 和 `scripts/server-product-check.sh` 在构建开始时校验产品角色，防止误用分布式工程。
- 108 的 `/system/media/bootanimation.zip` 已保存为 `resources/boot/bootanimation-108.zip`。
- 108 与本地文件 SHA-256 均为 `e8dce6779a307ec474e35f40e00b04fe3b9b55f1d253b07e39da0cbea88754b8`。
- 动画参数为 1920×512、24 fps，服务器包固定携带这份文件。

## ARM64 构建验证

- `scripts/build-linux-server.sh --target aarch64-unknown-linux-gnu` 构建成功。
- 服务器包：`release/hvideo-server-0.1.0-linux-aarch64.tar.gz`。
- 包 SHA-256：`0dc7e7e0d09ad3c8f800e0001bf0c6f67de567725d5fc9448a43ead921be547f`。
- `hvideo-server` 和 `hvideo-watchdog` 均为 ARM64 ELF；包内有 108 启动动画，未发现 `distributed-matrix` 文件。
- 这次生成的是独立服务器 ARM64 应用包；尚未生成可刷写的独立服务器整机 ROM，因此不能把该 tar.gz 当作刷机镜像。
