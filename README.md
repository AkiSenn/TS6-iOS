# TS6 iOS

<p align="center">
  <img src="docs/ts6-icon-white.png" width="160" alt="TS6 iOS 图标">
</p>

适用于 **iOS 14.0+** 的非官方开源 TeamSpeak 3/6 客户端，基于 [langstaffe/MobileSpeak](https://github.com/langstaffe/MobileSpeak)（commit `d2e8795`，MIT 协议）进行 iOS 14 向下兼容移植，使用 SwiftUI、UIKit、`AVAudioEngine` 与 Rust 核心（`tsclientlib` + `audiopus` + `earshot` + `nnnoiseless`）构建，不包含 TeamSpeak 官方闭源 SDK。

## 安装

从 GitHub Actions 构建产物或 Releases 下载 `TS6-iOS.ipa`：

- **TrollStore**：直接导入 IPA 安装（推荐 iPhone XR / iOS 14 巨魔环境）。
- **越狱设备**：使用 TrollStore、Filza 或其他签名工具安装。

首次连接本地或远程服务器时，请允许本地网络与麦克风权限。

## 兼容性

- **iOS 14.0 及以上**（已在 iPhone XR / iOS 14.8 场景下完成 API 兼容适配）
- arm64 / arm64e 真机设备
- TeamSpeak 3 / 6 服务器（Opus Voice / Opus Music）

## 主要功能

- 服务器直连、书签保存、服务器密码加密存储（Keychain）与自动重连
- 身份密钥生成、持久化与端到端协议加密
- 频道树浏览、子频道展示、Spacer 排版与加密频道加入
- 频道创建、编辑、移动与删除管理
- Opus 语音收发、按住说话（PTT）与 WebRTC VAD 自动语音激活
- 内置纯 Rust **RNNoise** 实时降噪与接收端自动增益（AGC）
- 单用户独立音量调节（0%–300%）与网络质量延迟/丢包实时图表
- 频道聊天、服务器聊天、私聊与未读角标
- 频道文件浏览、上传、下载、重命名、删除与缓存管理
- 头像上传/裁剪/清除、成员服务器组/频道组图标显示
- 锁屏及切换应用后的后台音频通话
- 多语言支持（含简体中文 / 繁体中文 / English 等）

> 说明：为保持 iOS 14 最佳兼容性与安装包体积，本移植版暂未打包基于 ONNX Runtime 的增强模型降噪（`sherpa-onnx`），默认采用纯 Rust 内置 RNNoise 降噪。

## 编译

推送到 `main`、`master` 或 `feat/mobilespeak-ios14` 后，GitHub Actions（`macos-15`）会自动编译 Rust `aarch64-apple-ios` 静态库并打包未签名的 `TS6-iOS.ipa`。也可在仓库 Actions 页面手动触发 **Build unsigned iOS app**。

## 许可与致谢

- 上游客户端与 Rust 核心来自 [langstaffe/MobileSpeak](https://github.com/langstaffe/MobileSpeak)（MIT License），详见 [LICENSE](LICENSE) 与 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。
- 底层协议栈基于 [ReSpeak/tsclientlib](https://github.com/ReSpeak/tsclientlib)（MIT OR Apache-2.0）。

## 免责声明

本项目是独立开发的非官方社区客户端，与 TeamSpeak 及其公司不存在隶属、合作、授权或背书关系。TeamSpeak 名称、标识及相关商标归其权利人所有。
