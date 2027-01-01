# 打 IPA

iOS 的 `.ipa` 里必须是 Xcode 编译出来的 arm64 `.app`，所以无论哪条路，都绕不开一台装着 Xcode 的 macOS。
下面两条路任选，产出物大小与行为一致。

---

## 路线 A：GitHub 云 Mac（不用本地 Mac）

仓库里已经有 `.github/workflows/build-ipa.yml`，用 GitHub 免费的 macOS runner 编译并打包。

**触发**

- 网页触发：仓库 → **Actions** → 左侧 **Build IPA** → **Run workflow**
- 或推标签：`git push origin v1.0`

**产出**

跑完后在本次 run 页面的 **Artifacts** 里下载 `LiveActivityProbe-unsigned-ipa`，解压得到 `LiveActivityProbe-unsigned.ipa`。
workflow 中间会自动做三件事：确认 `LiveActivityProbeWidgetExtension.appex` 已嵌进 `app/PlugIns/`、确认 `NSSupportsLiveActivities` 为 `true`、确认 `.app` 存在——任一项不过就直接失败，不会给你一个装不上的空包。

**这是未签名 IPA，怎么装**

未签名包不能直接安装，需要重签：

| 工具 | 说明 |
|---|---|
| Sideloadly / AltStore | 用你自己的 Apple ID 重签后侧载；免费账号签名 7 天过期，需重签 |
| eSign / 爱思助手 | 手机上自签，适合已越狱或企业签环境 |
| Xcode | 直接把 `LiveActivityProbe.xcodeproj` 打开跑，调试探针用这个最省事 |

> 免费 Apple ID 签名后，App Group 与 Live Activity 能力通常不可用——如果目标是验证 App Group 读写与灵动岛交互，真实有效的做法是路线 B（用自己的开发者账号签名），或直接在 Xcode 里用个人 Team 真机调试。

**要出可直装的签名 IPA**，workflow 需要补证书（进阶）：在仓库 Settings → Secrets 里加 `BUILD_CERTIFICATE_BASE64`、`P12_PASSWORD`、`PROVISIONING_PROFILE_BASE64`、`TEAM_ID`，然后 archive 时去掉 `CODE_SIGNING_ALLOWED=NO`，改用
`xcodebuild -exportArchive -archivePath ... -exportOptionsPlist ExportOptions.plist -exportPath ...`。
仓库根目录的 `ExportOptions.plist` 已备好，把 `teamID` 换成你的即可。

---

## 路线 B：本地 Mac（有开发者账号，出可直装 IPA）

```bash
# 1. 归档（会自动包含 Widget Extension）
xcodebuild archive \
  -project LiveActivityProbe.xcodeproj \
  -scheme LiveActivityProbe \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath build/LiveActivityProbe.xcarchive

# 2. 导出 IPA（先改 ExportOptions.plist 里的 teamID）
xcodebuild -exportArchive \
  -archivePath build/LiveActivityProbe.xcarchive \
  -exportOptionsPlist ExportOptions.plist \
  -exportPath build/ipa
```

`build/ipa/LiveActivityProbe.ipa` 即可直接安装 / 分发。

> `method` 取值：`development`（注册设备调试）· `ad-hoc`（指定 UDID 分发）· `app-store`（提审）· `enterprise`（企业内部分发）。

---

## 排错

| 现象 | 原因 / 处理 |
|---|---|
| `xcodebuild: error: The project does not contain a scheme named "LiveActivityProbe"` | 用的是别人克隆下来但没共享 scheme 的工程。本仓库已含 `LiveActivityProbe.xcodeproj/xcshareddata/xcschemes/LiveActivityProbe.xcscheme`，确认它跟着提交了；自己新建工程时记得勾 Shared |
| `Signing for "LiveActivityProbe" requires a development team` | 本地路线需要在两个 target 里选 Team；CI 路线用 `CODE_SIGNING_ALLOWED=NO` 绕过 |
| workflow 报 `appex 没有被嵌入` | `Embed Foundation Extensions` 阶段缺失，检查 target 的 Build Phases |
| 装上了但 Live Activity 不出现 | 设置 → 通知 → 实时活动 是否允许；`NSSupportsLiveActivities` 是否为 `YES`；机型是否为灵动岛机型 |
| App 顶部显示「App Group 不可用」 | Bundle ID 与 App Group 没改成自己账号下的值，或 entitlements 没跟随签名写入 |
| `minimum deployment target 17.0` 报错 | runner 的 Xcode 太旧（需 15.0+），`macos-14` 镜像满足；`macos-13` 需手动切 Xcode 15 |
