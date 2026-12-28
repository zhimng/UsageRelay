# UsageRelay

[简体中文](README.md)

Syncs the AI quotas that [CodexBar](https://github.com/steipete/CodexBar) shows on your Mac to your own iCloud, so your iPhone can show them too. This repository holds the Mac app.

<p>
  <img src="docs/images/window-en.png" width="260" alt="Sync page in light appearance, listing each quota">
  <img src="docs/images/night-en.png" width="260" alt="Sync page in dark appearance">
  <img src="docs/images/settings-en.png" width="260" alt="Settings page">
</p>

The readings shown are made up.

## Features

- Reads the CodexBar snapshot every minute and uploads it when it has changed. Keeps syncing after you close the window, without a menu bar icon.
- Shows how much of each quota is left and when it resets. Quotas that will run out early are orange. The mark on each bar is the time left.
- Supports Codex, Claude, Gemini, Antigravity and DeepSeek. The Gemini and Claude quotas of Antigravity are shown separately.
- Light and dark appearance, English and Simplified Chinese.

**The iPhone app is not on the App Store yet.** Until then the Mac app shows your quotas in its own window and keeps the data ready in your iCloud.

## Install

You need macOS 14 or later, an iCloud account signed in on the Mac, and CodexBar installed and running.

1. Download `UsageRelay-<version>.zip` from [Releases](https://github.com/zhimng/UsageRelay/releases/latest) and unzip it.
2. Drag UsageRelay into Applications and open it.
3. Choose the snapshot folder and confirm the CodexBar folder in the system dialog. If it is not preselected, press ⌘⇧G and enter:
   - CodexBar: `~/Library/Group Containers/Y5PE65HELJ.com.steipete.codexbar/`
   - [CodexBar Mobile](https://github.com/o1xhack/CodexBar-Mobile): `~/Library/Group Containers/3TUERHN53E.com.steipete.codexbar/`
4. To keep it syncing, turn on "Start at login" in Settings.

The download is notarized by Apple. To update, replace the app with the new version. The folder permission and settings stay. UsageRelay does not update itself.

If macOS asks for Full Disk Access, you do not need to allow it.

## Privacy

- Reads only `widget-snapshot.json` in the folder you chose, with read-only access.
- Uploads quota percentages, reset times, balances, daily token and cost statistics, and the name of this Mac. It does not upload accounts, email addresses or keys.
- The data goes only to the private database of your own iCloud. Each upload replaces the last one and no earlier record is kept. There is no analytics and no developer server.

See the [privacy policy](PRIVACY.md#english) for details.

## Questions

**A service shows "No reading".** CodexBar gave no data for it this time. Check that CodexBar itself shows a quota for that service.

**It says CodexBar stopped at some time.** The snapshot has not changed for a while. Check that CodexBar is running.

**How many Macs can sync?** One for now. Several Macs would overwrite each other.

**How do I stop syncing?** Choose "Quit and stop syncing" in Settings. Deleting the app does not delete the record in iCloud. To remove it, look for UsageRelay in System Settings under iCloud storage.

For anything else, open an [issue](https://github.com/zhimng/UsageRelay/issues). Hide any usage you do not want to publish before you attach a screenshot.

## Development

- [UsageRelay/](UsageRelay/README.md): the Mac app, with how to build, test and release it (in Chinese).
- `Shared/`: data model, rules, iCloud access, translations and styles shared with the iPhone app.

## License

[MIT](LICENSE). UsageRelay is an independent project. It is not affiliated with CodexBar, OpenAI, Anthropic, Google or DeepSeek. Their names belong to their owners.
