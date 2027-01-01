# LiveActivityProbe · 全局悬浮 UI 交互探针

一个可编译运行的 iOS 工程（SwiftUI + ActivityKit + AppIntents），专门用来回答一个问题：**“系统级悬浮 UI（灵动岛 / 锁屏 Live Activity）上的交互，到底能不能被真实触发，并且跳进程写回共享状态？”**

工程把每一次交互都落成一条带时间戳的事件记录，写在 App Group 里，主 App 界面实时显示最近 10 条。这样“点没点到、有没有写回、有没有刷新”都能被观测，而不是凭感觉。

---

## 1. 工程结构

```
LiveActivityProbe/
├── LiveActivityProbe.xcodeproj
├── Shared/                        # ← 两个 target 都要包含
│   ├── ProbeAttributes.swift      # ActivityAttributes：count / lastEvent / lastUpdated
│   └── SharedStore.swift          # App Group 读写 + 事件字典 + deep link 常量
├── App/
│   ├── LiveActivityProbeApp.swift # @main，onOpenURL 收 deep link
│   ├── ActivityController.swift   # 启动 / 更新 / 结束 + 状态轮询
│   ├── ContentView.swift          # 三按钮 + 最近 10 条日志
│   ├── Info.plist                 # NSSupportsLiveActivities=YES、URL Scheme
│   └── LiveActivityProbe.entitlements
└── Widget/
    ├── LiveActivityProbeWidgetBundle.swift
    ├── ProbeLiveActivityWidget.swift   # compact / expanded / 锁屏降级三套视图
    ├── ProbeIntents.swift              # FeedIntent / PetIntent / OpenAppIntent / RefreshIntent
    ├── LiveActivityRefresher.swift     # AppIntent 改完共享区后 update 回 Activity
    ├── Info.plist
    └── LiveActivityProbeWidget.entitlements
```

App Group 名：`group.com.example.LiveActivityProbe`
Bundle ID：`com.example.LiveActivityProbe` + `.LiveActivityProbeWidget`

---

## 2. 上手三件必改的事

1. **Bundle ID**：两个 target 的 `PRODUCT_BUNDLE_IDENTIFIER` 改成你自己的前缀（Widget 必须是 `主AppID.xxx` 这种前缀关系）。
2. **Team**：两个 target 的 Signing & Capabilities 里选你的开发者 Team。
3. **App Group**：两个 target 都勾上 App Groups，并与代码里的常量保持一致。
   改 ID 时要同时改这三处，否则共享区一定是空的：
   - `Shared/SharedStore.swift` → `SharedStore.appGroupID`
   - `App/LiveActivityProbe.entitlements`
   - `Widget/LiveActivityProbeWidget.entitlements`

跑起来之前确认环境：

| 项目 | 要求 |
|---|---|
| iOS | 17.0+（`Button(intent:)` 是 iOS 17 API） |
| Xcode | 15.0+ |
| 设备 | **必须真机**，且 iPhone 14 Pro 及以上 / iPhone 15 全系才有灵动岛（模拟器不显示灵动岛，目标 1 测不了，只能测锁屏形态） |
| 系统开关 | 设置 → 通知 → 实时活动 允许开；设置 → LiveActivity探针 → 实时活动 打开（首次启动请求后才出现这个条目） |

界面顶部会直接把「App Group 可用性 / 实时活动开关 / Activity 运行状态」显示出来，先看这三项全绿，再开始点按钮。

---

## 3. 验证矩阵（对着 5 个目标逐条过）

### 目标 1：灵动岛 compact / expanded 可显示、可点击

操作：点「启动 Live Activity」→ 回桌面（别杀 App）→ 看灵动岛。

| 观察点 | 预期 |
|---|---|
| compact | 左侧是 `plus.circle.fill`（可点），右侧是计数数字 |
| expanded | 长按灵动岛展开：左侧大号计数、右侧 `lastEvent` + 时间、底部三个按钮 |
| 点 compact 的加号 | 计数 +1，日志出现 `intentFeed` |
| 点 expanded 左侧计数区 | 日志出现 `intentPet`（count 不变） |

判据：**日志里出现 `intentFeed` / `intentPet`，且计数真的变了** = 悬浮 UI 上的 AppIntent 被系统执行了。

> 如果 compact 加号点了没反应、只有整块灵动岛能点开 App，说明当前系统版本 / 机型对 compact 区交互有限制——这本身就是探针要记录的结论。

### 目标 2：AppIntent 触发并写回共享状态

操作：在灵动岛 expanded 或锁屏卡片上，依次点「+1」「打开App」「刷新」。

| 按钮 | 预期日志 | 共享区变化 |
|---|---|---|
| +1 | `intentFeed` | count +1，lastEvent=intentFeed |
| 打开App | `intentOpenApp` →（App 被拉起）→ `deeplinkOpen` | lastEvent 依次刷新 |
| 刷新 | `intentRefresh` | count 不变，lastUpdated 更新 |

判据：**App 界面上的 count / lastEvent 与 Live Activity 上显示的一致**。AppIntent 跑在 Widget Extension 进程里，界面能读到说明 App Group 跳进程读写通了。

### 目标 3：主 App 写入 → Live Activity 实时刷新

操作：App 内点「更新状态（count + 1）」。

判据：**1 秒内**灵动岛 / 锁屏卡片上的数字跟着变，日志出现 `activityUpdate`。这里走的是 `Activity.update(_:)` 本地更新，不等系统下一次自动刷新。

反方向也测一遍：在 Live Activity 上点 +1，回到 App，界面数字应在 0.6 秒内自动同步（控制器在轮询共享区）。

### 目标 4：锁屏 / 通知中心降级形态仍可点

操作：锁屏 → 找到本 App 的 Live Activity 卡片（通知中心里同样是这张卡片）。

| 观察点 | 预期 |
|---|---|
| 卡片上的三个按钮 | 可直接点击，与灵动岛上的行为一致 |
| 点卡片空白区 | 打开 App，日志出现 `lockScreenTap`（不是 `deeplinkOpen`） |

判据：**锁屏态下按钮写回了共享区**。这条最容易翻车，也是降级显示能不能当交互入口的关键。

### 目标 5：事件记录完整性

把上面几轮走完，最终日志里应该能凑齐这 9 个事件名的全部（`intentPet` 只有点计数区才出现）：

```
activityStart · activityUpdate · intentFeed · intentPet
intentRefresh · intentOpenApp · deeplinkOpen · lockScreenTap · activityEnd
```

---

## 4. 事件字典

| 事件 | 触发位置 | 写入进程 |
|---|---|---|
| `activityStart` | 主 App「启动 Live Activity」 | App |
| `activityUpdate` | 主 App「更新状态」 | App |
| `intentFeed` | 三处「+1」 | Widget Extension |
| `intentPet` | 灵动岛 expanded 点计数区 | Widget Extension |
| `intentOpenApp` | 三处「打开App」 | Widget Extension |
| `intentRefresh` | 三处「刷新」 | Widget Extension |
| `deeplinkOpen` | `widgetURL(source=dynamicisland/intent)` → `onOpenURL` | App |
| `lockScreenTap` | `widgetURL(source=lockscreen)` → `onOpenURL` | App |
| `activityEnd` | 主 App「结束 Live Activity」 | App |

共享区四个 Key（`SharedStore.Key`）：`count`、`lastEvent`、`lastUpdated`、`eventLog`（最多保留 40 条，界面显示 10 条）。

---

## 5. 已知坑（踩了先看这里）

- **点了没反应，九成是 App Group 没授权**：界面顶部「App Group」会显示红色不可用。代码用 `containerURL(forSecurityApplicationGroupIdentifier:)` 判断，比 `UserDefaults(suiteName:)` 可靠——后者没授权也不报错，只会静默写到本地。
- **模拟器没有灵动岛**：目标 1 必须真机。锁屏 / 通知中心形态模拟器可以看。
- **Widget 进程里的 `update` 会被节流**：AppIntent 里刷新是“立即”发起的，但系统可能合并 / 延迟渲染。要验证真正的高频实时，用主 App 侧 `Activity.update` 或 ActivityKit push。
- **Live Activity 有数量上限**（iOS 16 起同时最多 5 条）：启动前代码会先把旧的 `end` 掉，避免叠一堆。
- **锁屏视图高度有硬限制**（约 160pt）：再加控件就会被裁。三按钮 + 数字已经接近上限。
- **compact 区只能放 Button / Toggle**，普通手势不会被执行；非按钮区域由 `widgetURL` 兜底跳 App。
- **首次运行前建议删 App 重装**，清掉上一次探针留在 App Group 里的旧数据。
- 真机调试时保持 Xcode 连着：`intentFeed` 之类断点可以打在 `FeedIntent.perform()` 里，能直接确认进程切换。

---

## 6. 兜底：工程打不开时用 XcodeGen

`.xcodeproj` 是手写生成的。万一你的 Xcode 版本对 `objectVersion = 56` 有意见，用 `project.yml` 重新生成即可：

```bash
brew install xcodegen
xcodegen generate      # 覆盖生成 LiveActivityProbe.xcodeproj
open LiveActivityProbe.xcodeproj
```

生成后同样要做第 2 节的三件必改事项（ID / Team / App Group）。
