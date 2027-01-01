# 铃组定时 BellSet

为胖总定制的 iOS 定时软件，功能参考 ChimeSet：整组闹钟一键开关、整点报时、番茄钟、快速闹钟、朗读标题。

## 功能

- **闹钟组**：多个闹钟放一组，一个开关整组开启/关闭，无数量限制
  - 指定时间：一组固定时刻（如早间日程 7:00 起床、7:30 早餐、8:00 出门），可选星期几
  - 每小时报时：时段内每小时第 X 分钟响（如工作日 9:50–17:50 每小时提醒活动）
  - 时段间隔：某时段内每隔 X 分钟响（如 9:00–17:00 每 30 分钟提醒一次）
  - 间隔序列：从开启时刻起按步骤间隔响（番茄钟 25 分钟专注 → 5 分钟休息，可循环）
- **快速闹钟**：5/10/15/25/30/60 分钟预设、自定义分钟、指定时刻；一次性，响过自动消失
- **接下来**：下一个闹钟大倒计时 + 未来 48 小时列表
- **声音**：4 种内置提示音（清脆铃声/叮咚/柔和木琴/急促提醒）+ 系统默认，可试听
- **朗读**：可朗读标题、可报时；App 打开或点开通知时朗读，锁屏以通知声音+横幅提醒
- 内置模板：早间日程、整点报时、番茄钟、半小时提醒、喝水提醒
- **OTA 升级**：设置里「检查更新」自动对比 GitHub 最新版，有新版提示并一键下载；打开 App 每天自动检查一次。AltStore / SideStore 订阅源：`https://raw.githubusercontent.com/wypxhcxy/bellset-timer/main/altstore-source.json`，订阅后新版直接在里面更新

## 系统要求

- iOS 16.0 或更高（iPhone XS Max、iPad Air 4 均可）
- 需允许通知

## 构建 IPA

本机是 Linux、没有 Xcode，IPA 由 GitHub Actions 的 macOS 机器编译：

1. 把本目录推到 GitHub 仓库 main 分支
2. Actions 自动运行 `Build unsigned IPA`：XcodeGen 生成工程 → xcodebuild 编译（未签名）→ 打包 `BellSet-unsigned.ipa`
3. IPA 在 Actions 的 Artifacts 和 Releases 里下载

本地有 Mac 时：`brew install xcodegen && xcodegen generate` 后用 Xcode 打开 `BellSet.xcodeproj`。

## 安装

未签名 IPA 不能直接装，用自己的 Apple ID 签名后安装，任选其一：
AltStore / SideStore / ESign / ASSPP 等侧载工具。免费 Apple ID 签名一般 7 天有效，到期重签即可，数据不丢。

## 已知限制

- iOS 待发通知上限 64 条：本 App 排最近 60 条，打开 App 时滚动补排；长期不打开，远期闹钟需打开一次补排
- 静音模式下普通通知声音会被系统压低（iOS 限制，关键提醒需苹果特殊权限）
- 锁屏时不能自动朗读标题（iOS 限制），以提示音+横幅提醒，点开通知会朗读
