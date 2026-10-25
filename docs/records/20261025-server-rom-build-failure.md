# 独立服务器 ROM 构建记录

日期：2026-10-25。

尝试使用 `scripts/build-server-rom.sh` 从 RK3566 SDK 打包独立服务器 ROM。服务器 ARM64 程序包和 108 启动动画校验通过，但整机 ROM 未通过最终验证，未交付、未刷机。

失败原因：厂商 SDK 的 Buildroot 输出目录同时保存分布式系统的 target 和配置。SDK 的 `build.sh updateimg` 会重新载入 DMS 配置，恢复 `distributed-matrix` 主机身份；在清理旧 target 后，Buildroot 包安装状态又不足以恢复完整 target，rootfs 生成失败。

构建过程中生成的 `release/hvideo-server-rom-1.0.0-rk3566.img` 未通过校验，不可刷写或交付。当前不能声称已生成独立服务器 ROM。后续必须复制或隔离一份 RK3566 SDK 输出目录，在隔离输出中构建服务器 rootfs，再执行分布式文件缺席检查和镜像验证。
