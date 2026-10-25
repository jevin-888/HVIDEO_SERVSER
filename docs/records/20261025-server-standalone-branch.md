# 点歌服务器独立分支

记录日期：2026-10-25。

- 服务器交付分支为 `server`，工作目录为 `D:\HVIDEO\Hvideo_server`。
- 分布式系统仍是 `D:\HVIDEO\Distributed Matrix System`，不参与服务器构建。
- `server-product.env` 和 `scripts/server-product-check.sh` 在构建开始时校验产品角色，防止误用分布式工程。
- 108 的 `/system/media/bootanimation.zip` 已保存为 `resources/boot/bootanimation-108.zip`。
- 108 与本地文件 SHA-256 均为 `e8dce6779a307ec474e35f40e00b04fe3b9b55f1d253b07e39da0cbea88754b8`。
- 动画参数为 1920×512、24 fps，服务器包固定携带这份文件。
