# UsageRelay

[English](README.en.md)

把 Mac 上 [CodexBar](https://github.com/steipete/CodexBar) 显示的 AI 额度同步到你自己的 iCloud，让 iPhone 也能看到。这个仓库是 Mac 端。

<p>
  <img src="docs/images/window-zh.png" width="260" alt="日间外观的同步页，列出各项额度">
  <img src="docs/images/night-zh.png" width="260" alt="夜间外观的同步页">
  <img src="docs/images/settings-zh.png" width="260" alt="设置页">
</p>

图中为虚构读数。

## 功能

- 每分钟读取一次 CodexBar 的快照，内容有变化时上传。关闭窗口后继续在后台同步，没有菜单栏图标。
- 显示每项额度还剩多少、何时重置，会提前用完的用橙色标出。进度条上的竖线是剩余时间。
- 支持 Codex、Claude、Gemini、Antigravity 和 DeepSeek。Antigravity 的 Gemini 和 Claude 额度分开显示。
- 日间和夜间外观，简体中文和英文。

**iPhone App 还没有上架。** 现在单独安装 Mac 端，可以在它的窗口里查看额度，数据会先存进你的 iCloud。

## 安装

需要 macOS 14 或更新版本，已登录 iCloud，并且装有正在运行的 CodexBar。

1. 在 [Releases](https://github.com/zhimng/UsageRelay/releases/latest) 下载 `UsageRelay-版本号.zip` 并解压。
2. 把 UsageRelay 拖进「应用程序」，然后打开。
3. 点「选择快照目录」，在系统面板里确认 CodexBar 的目录。没有自动定位时按 ⌘⇧G，输入：
   - CodexBar：`~/Library/Group Containers/Y5PE65HELJ.com.steipete.codexbar/`
   - [CodexBar Mobile](https://github.com/o1xhack/CodexBar-Mobile)：`~/Library/Group Containers/3TUERHN53E.com.steipete.codexbar/`
4. 想让它一直同步，就在设置里打开「开机时启动」。

安装包由 Apple 公证。更新时下载新版替换旧版，目录授权和设置会保留。UsageRelay 不会自动更新。

如果系统询问是否允许完全磁盘访问，不需要允许。

## 隐私

- 只读取你选中目录里的 `widget-snapshot.json`，对该目录只有只读权限。
- 上传额度百分比、重置时间、余额、每日 Token 和费用统计，以及这台 Mac 的名称。不上传账号、邮箱和密钥。
- 数据只存进你自己 iCloud 的私有数据库，每次覆盖上一次，不保留旧记录。没有统计分析，也不连接开发者的服务器。

完整说明见[隐私政策](PRIVACY.md)。

## 常见问题

**某个服务显示「没有读数」。** CodexBar 这次没有提供它的数据。先在 CodexBar 里确认能看到该服务的额度。

**显示「CodexBar 停在某个时间」。** 快照很久没有更新，确认 CodexBar 正在运行。

**能同步几台 Mac？** 目前只支持一台。多台同时运行时会互相覆盖。

**怎么停止同步？** 在设置里点「退出并停止同步」。删除 App 不会删除 iCloud 里的那条记录，需要时在系统设置的 iCloud「管理储存空间」里查找并删除。

其他问题请提交到 [Issues](https://github.com/zhimng/UsageRelay/issues)，截图前请遮住不想公开的用量。

## 开发

- [UsageRelay/](UsageRelay/README.md)：Mac App，包括构建、测试和发布方法。
- `Shared/`：和 iPhone App 共用的数据模型、判断规则、iCloud 读写、译文和界面样式。

## 许可

[MIT](LICENSE)。UsageRelay 是独立项目，与 CodexBar、OpenAI、Anthropic、Google 和 DeepSeek 没有关联，相关名称归各自所有者。
