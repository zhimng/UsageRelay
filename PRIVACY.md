# 隐私政策

[English](#english)

生效日期：2026 年 12 月 28 日。适用于 UsageRelay 的 Mac App、iPhone App 和小组件。

**开发者不收集你的任何数据。** UsageRelay 没有账号、广告、统计分析或第三方 SDK，也没有开发者的服务器。

## 读取什么

Mac App 只读取你在系统面板中选中的 CodexBar 目录里的 `widget-snapshot.json`，权限是只读。

## 保存什么、存在哪里

Mac App 把下列内容写入你自己 iCloud 的私有数据库：

- 各项服务的额度百分比、重置时间和余额
- 每日 Token 和费用统计
- 读数时间，以及这台 Mac 的名称

其中不包括账号、邮箱、密码、密钥和对话内容。数据库里只有一条记录，每次上传都会覆盖上一次。私有数据库只有登录同一个 Apple 账户的设备能读取，开发者看不到。iCloud 由 Apple 提供，适用 Apple 的隐私政策。

iPhone App 从这条记录读取数据，并在手机上缓存最近一次的内容，供断网时和小组件使用。在手机上退出 iCloud 后，App 会清除缓存。

界面设置和目录授权只保存在各自的设备上。

## 删除数据

- 停止同步：在 Mac App 的设置里点「退出并停止同步」，或删除 App。
- 删除 iCloud 里的记录：在 Apple 账户的 iCloud 储存空间管理中查找 UsageRelay 并删除其数据。
- 删除手机上的缓存：删除 iPhone App。

## 变更和联系

政策有变化时会更新本页，修改记录可以在这个仓库的提交历史中查看。有问题请在 [Issues](https://github.com/zhimng/UsageRelay/issues) 提出，请不要在公开的 Issue 里填写个人信息。

---

<a id="english"></a>

# Privacy Policy

Effective December 28, 2026. Covers the UsageRelay Mac app, iPhone app and widgets.

**The developer does not collect any of your data.** UsageRelay has no accounts, ads, analytics or third-party SDKs, and there is no developer server.

## What is read

The Mac app reads only `widget-snapshot.json` in the CodexBar folder that you choose in the system dialog. Access is read-only.

## What is stored, and where

The Mac app writes the following to the private database of your own iCloud:

- Quota percentages, reset times and balances of each service
- Daily token and cost statistics
- The time of the reading and the name of the Mac

This does not include accounts, email addresses, passwords, keys or conversations. The database holds one record, and each upload replaces the last one. Only devices signed in to the same Apple Account can read the private database. The developer cannot see it. iCloud is provided by Apple under Apple's privacy policy.

The iPhone app reads this record and keeps the latest copy on the phone, for use offline and in widgets. It clears the copy after you sign out of iCloud on the phone.

Display settings and the folder permission stay on each device.

## Deleting your data

- Stop syncing: choose "Quit and stop syncing" in the settings of the Mac app, or delete the app.
- Delete the record in iCloud: find UsageRelay in the iCloud storage settings of your Apple Account and delete its data.
- Delete the copy on the phone: delete the iPhone app.

## Changes and contact

Changes to this policy are published on this page, and the commit history of this repository shows them. For questions, open an [issue](https://github.com/zhimng/UsageRelay/issues). Please do not post personal information in a public issue.
