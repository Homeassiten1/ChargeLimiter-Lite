# ChargeLimiter Lite

基于 [lich4/ChargeLimiter](https://github.com/lich4/ChargeLimiter) v1.7（GPL-3.0）的精简二次开发版本。
思路是**扔掉原来的网页 UI，保留 daemon 的充电控制后端**，只暴露最常用的几项能力，并新增"按时段充电"。

- Bundle ID：`chaoge.ChargeLimiterLite`（与旧版 `chaoge.ChargeLimiter` 可共存）
- 版本：`1.6.5` / build `210`
- 本地端口：`1231`（旧版是 1230，避免两个 daemon 抢端口）
- 配置/统计/日志：`/var/root/cldente.conf`、`cldente.db`、`cldente.log`（与旧版隔离）
- URL Scheme：`cllite`

## 界面保留的功能

1. 正在充电开关（手动开始 / 停止充电，走 `set_manual_charge`；和"停止充电阈值"不是一回事，别再混）
2. 快速充电开关（`acc_charge`，即"插电时短时间内允许大电流快充"）
3. 当前电量（大环 + 数字）
4. 电池健康度 = `NominalChargeCapacity / DesignCapacity`
5. 电池描述（`AdapterDetails.Description`，如 `pd charger` → 显示"PD 快充"）
6. 充电功率（`AdapterDetails.Watts`，取不到时用 `Voltage × Current` 估算）


## 主题 / 充电协议

- 外观两态：标题栏右上角太阳 / 月亮图标一键切换，选择存 `localStorage`。切换时用 `cltheme://light|dark` 通知原生层同步状态栏文字颜色和窗口底色。
- 页面顶部保留状态栏高度（原生注入 `--sat`/`--sab` CSS 变量），标题不再压到时间、电量上。
- 充电协议卡：读 `AdapterDetails` 的 `Watts`（当前握手功率）、`UsbHvcHvcIndex` + `UsbHvcMenu`（当前档位与充电器可用档位列表，mV/mA 换算成 V/A），当前档位在列表里加粗。

## 按时段充电

页面底部"按时段控制"开关，逻辑在 daemon 的 `onBatteryEvent()` 里：

让权是**锁存**的：一旦交给系统，就不再按时间收回，只有拔线才归还。

| 事件 | 谁控制 | 行为 |
| --- | --- | --- |
| 到开始时间（默认 `22:00`）且插着电 | 系统"优化电池充电"(OBC) | `resetBatteryStatus()` **只做一次**，把白天打的 inhibit 清掉；之后 daemon 不写任何充电状态 |
| 到结束时间（默认 `06:00`） | 仍然 OBC | 什么都不做，继续让权。哪怕已经 100%，也不收回 |
| 拔出电源 | 本 daemon | `handover_latch` 清 `NO`，控制权归还；下次插电按"停止充电阈值"控制 |
| 窗口内拔了又插 | 仍然 OBC | 锁存保持，不重复 reset |

> 换句话说：**一天里拔过一次线，阈值控制才生效**。整天连着电源的日子，OBC 会一路管到 100%。
> 让权依赖系统 OBC 是开着的（`disable_smart_charge = NO`，启动/启用时会自动确保打开）。手动"正在充电"开关优先级最高，30 分钟后回到当前状态。

- 滚轮上下淡出用静态渐变遮罩（`.wfade`），不用 `-webkit-mask-image`——后者在 UIWebView 里滚动时会让整列数字不绘制。
- 起止时间用"闹钟式"双列滚轮选（小时 00–23 / 分钟 00–59，1 分钟步进，**上下循环**），支持跨零点（22:00~06:00 这种）。
- 阈值 50%–100%：滑块粗调 + `−` / `+` 按钮微调，保存时写入 `charge_above` 与 `charge_below = max(5, above - 5)`。
- 起止时间设成相同 = 全天让权（拔线才退出）。

- daemon 里有一个 30 秒的定时器：负责在开始时间自动进入让权，并轮询确认电源是否还在（拔电事件本身也会即时判定，定时器只是兜底）。
- 手动"开始/停止充电"优先级最高，30 分钟内不被自动策略覆盖，插拔电源立即失效。

配置项（`/var/root/cldente.conf`）：`sched_enable`、`allow_start`、`allow_end`、`charge_above`、`charge_below`、`handover_latch`、`mode`、`acc_charge` 等，原有键名全部保留。

## 与旧版共存

旧版 ChargeLimiter 若还在运行，两个 daemon 会同时写 `AppleSmartBattery` 属性、互相打架。
装 Lite 后请**把旧版停用**（关掉旧版里的全局开关，或直接卸载）。端口和配置文件已经隔离，不会互相覆盖数据。

## 构建

CI 走 GitHub Actions（`.github/workflows/build-tipa.yml`），macOS runner 上：

1. `brew install ldid`
2. `scripts/build_gcdwebserver.sh` —— 把 `third_party/GCDWebServer` 编成静态 `GCDWebServers.framework` 放到 `/opt/framework`（工程里 `FRAMEWORK_SEARCH_PATHS = /opt/framework`）
3. stub 掉 `/opt/MonkeyDev/bin/md`（原工程把打 deb 塞在 Run Script 里，出 tipa 用不到）
4. `xcodebuild -scheme ChargeLimiter -configuration Release -sdk iphoneos ARCHS=arm64 CODE_SIGNING_ALLOWED=NO`
5. 组装 `Payload/ChargeLimiter.app`（放入 `ChargeLimiterDaemon` 二进制），`ldid -S` 打 entitlements，zip 成 `.tipa`

产物在 Actions 的 artifact 与 Release 里，TrollStore 直接打开 `.tipa` 安装即可。

本地构建的话，需要 MonkeyDev + Theos 环境（原工程要求），或者直接改 CI 脚本在 macOS 上跑。

## 目录说明

- `ChargeLimiter/`：app 壳（`ui.mm`，UIWebView）、daemon（`daemon.mm`）、私有 API 封装（`utils.mm`）
- `www/`：纯手写单页 UI（无第三方库），旧版 vue/bootstrap 资源保留未删，避免 `float.html` / `history.html` 挂掉
- `third_party/GCDWebServer/`：vendored GCDWebServer（Core/Requests/Responses，BSD）
- `third_party/include/`：`IOKit/hid/IOHIDService.h` 的最小 shim（原工程依赖 Theos 私有头）
- `scripts/build_gcdwebserver.sh`：静态框架构建脚本

## 为了在纯 Xcode 环境（GitHub Actions）编译做的适配

原工程绑死了 MonkeyDev + Theos，CI 上做了这些最小改动：

- `kIOMasterPortDefault` → `MACH_PORT_NULL`（新 SDK 标记 iOS 不可用）
- `IORegistryEntrySetCFProperties`、`posix_spawn_file_actions_addchdir_np` 用 `dlsym` 调用（符号还在，只是头文件 unavailable）
- daemon 四个配置补 `INFOPLIST_FILE`（原本为空，Xcode 16 的 Validate 阶段会报错）
- 悬浮窗的 HID 触摸拖动回调已移除（依赖私有 `IOHIDEvent*` API，且 Lite 不提供悬浮窗入口）
- 链接时补 `-framework UIKit`（静态框架没有 autolink 记录）

## 安装

TrollStore 里直接打开 `ChargeLimiterLite_1.6.160.tipa` 安装，装完在桌面上是独立的一个 App（ID 与旧版不同）。

## 许可

原项目 GPL-3.0，本项目同样遵循 GPL-3.0，见 `LICENSE`。