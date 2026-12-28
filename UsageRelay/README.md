# Mac App 开发说明

安装和使用见[仓库首页](../README.md)。面向 macOS 14 及以上，沙盒运行，对 CodexBar 目录只有只读权限。未处理多账号。

## 构建和安装

需要 Xcode，并在 Xcode 中登录付费的开发者账号，因为 iCloud 需要签名授权。用自己的账号构建时，改掉 `project.yml` 里的 `DEVELOPMENT_TEAM` 和 `PRODUCT_BUNDLE_IDENTIFIER`，以及 `Relay.entitlements` 和 `../Shared/Cloud.swift` 里的 iCloud 容器。`install.sh` 会核对应用标识，也要一起改。

```sh
bash install.sh
```

脚本构建并签名，原位替换「应用程序」里的 UsageRelay，然后启动。目录授权和设置会保留。只构建不安装时用 `bash build.sh`，产物在 `lab/build.noindex`，不会被聚焦搜索收录。描述文件有效期一年，到期前重新运行一次 install.sh。

增删 Swift 文件后，在本目录运行 `xcodegen generate` 重新生成工程。

## 代码

- `App.swift` 启动、窗口和菜单，`Panel.swift` 界面。
- `Store.swift` 定时读取、目录授权和开机启动。
- `Health.swift` 判断读取和同步状态并给出说明，不依赖界面。
- `Snapshot.swift` 解析快照，`Transfer.swift` 上传、去重和重试。
- 数据模型、iCloud 读写、译文和界面样式在 `../Shared`。
- `Tools/Icon.swift` 用 `Tools/Icon.png` 生成 AppIcon.icns。

内容没有变化时不重复上传。上传后核对服务器返回的内容，不一致或失败时在下次检查重试。

## 验证

```sh
bash offline.sh
bash build.sh
bash test.sh
```

offline.sh 用虚拟数据验证解析、状态说明、记录编解码、上传去重和重试、文件边界，不联网。test.sh 分四个进程用容器内虚拟文件验证书签创建、恢复、原子替换及再次恢复。

以下命令读取真实快照，上传到 iCloud 后再读回核对，只输出来源、各项状态和读到的窗口名称，不输出数值。

```sh
/Applications/UsageRelay.app/Contents/MacOS/UsageRelay --verify
```

## 发布

1. 提高 `Info.plist` 里的版本号和构建号。
2. 在 `../docs/releases/版本号.md` 写更新说明，提交并推送到 main。
3. 运行 `bash release.sh`。

脚本用 Developer ID 签名、交给 Apple 公证，再创建标签和 GitHub Release，并附上 zip 安装包。加上 `--export` 时公证后停止，不发布。公证通常几分钟，有时要更久。等待 30 分钟仍没有结果时脚本会停下，之后运行 `bash release.sh --resume`，用同一个安装包接着等待并发布。

需要在仓库根目录的 `.env.release` 中写明 App Store Connect API 密钥的 `ASC_KEY_ID`、`ASC_KEY_PATH` 和 `ASC_ISSUER_ID`，该文件不进入 Git。发布还需要登录 GitHub 命令行工具 `gh`。

## iCloud

只用私有数据库，只有一条记录：类型 `UsageSnapshot`，名称 `latest`，字段 `payload` 是 JSON 数据。使用 Production 环境。修改记录类型或字段后，先用 Development 构建运行一次 `--verify` 生成结构，再到 CloudKit 控制台发布到 Production。

## 五项服务快照校验

助手仅在本机处理快照。按时长读取 Codex、Claude 和 Gemini 的主次窗口，Antigravity 优先采用 usageRows 中的 Gemini 与 Claude 分组。缺失窗口和重置时间保留为空。DeepSeek 只采用 balanceText，余额为零与无数据分开。仅保留白名单中的数值统计、日期与窗口字段，不复制身份、原始说明或模型外的自定义标签。

解析异常按以下方式处理。

- 单条记录格式错误只影响对应服务，该服务显示为缺失。所有记录都无法解析时按读取失败处理。
- 快照中存在但数值无效的时间窗口记入 invalidWindows，服务标记为部分数据。快照未提供的窗口不算异常。
- Antigravity 的分组标识无法识别时，缺少的分组记入 unavailable。全部无法识别时仍保留不分组的窗口。

iPhone 端把 unavailable 和 invalidWindows 都显示为没有读数。
