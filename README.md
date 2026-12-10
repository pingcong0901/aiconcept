# AIConcept · iOS

马来西亚车牌买卖、寄卖、保管与竞标的原生 iOS App（SwiftUI）。一个 App，三种角色：**客户**、**代理**、**管理员**。

## 环境要求
- Xcode 16 或以上
- iOS 17 或以上（iPhone / iPad）
- 不使用任何第三方库，只用 SwiftUI、Observation、Charts、PhotosUI、Core Image

打开 `AIConcept.xcodeproj` 直接运行。要装到真机，在 Signing & Capabilities 里选择你的 Team。

## 演示账号
| 角色 | 邮箱 | 密码 |
|---|---|---|
| 客户 | `ahmad@example.com` | `customer` |
| 代理 | `jason@example.com` | `agent` |
| 管理员 | `admin@aiconcept.my` | `admin` |

登录页也有三个角色的一键登录按钮（正式上架前删除）。注册需要有效的代理邀请码，例如 `AC001`。不登录可以用访客身份浏览；出价和查看记录需要登录。

## 五大页面 × 三种角色
| 页面 | 客户 | 代理 | 管理员 |
|---|---|---|---|
| 首页 | 品牌横幅、出售/保管/购买/成为代理快捷入口、进行中的竞标、精选车牌 | 代理 ID 卡、佣金统计、帮客户办理的快捷入口、最新客户线索 | 数据概览、近 7 天申请图表、快捷操作、待审核列表 |
| 商城 | 搜索；按位数、字母前缀、价格、状态筛选；排序；"我要这个车牌" | 同上，另可带代理 ID 分享给客户 | 同上，另可添加、编辑、改状态、删除车牌 |
| 竞标 | 进行中 / 即将开始 / 已结束，倒计时，出价 | 同客户 | 创建竞标、提前结束、联系得标者 |
| 记录 | 我的申请、我的出价（领先 / 被超越 / 得标） | 客户线索、佣金、推荐 | 按类型和状态查看所有申请，左滑批准/拒绝，上架到商城，创建代理账号 |
| 我 | 个人资料、服务、语言、帮助与支持 | 推荐二维码、代理工具 | 用户与代理管理（改角色、停用账号） |

## 设计
- 浅色模式为白色，深色模式为黑色，自动跟随系统（背景用 `systemBackground`，卡片用 `secondarySystemBackground`）。
- 主色只有黑和白，走 iOS 高级简约风格；状态颜色只用在小的胶囊标签上。
- 按钮统一用胶囊（`.capsulePrimary`、`.capsule(.secondary)`）和圆形（`.circle()`），定义在 `DesignSystem/Buttons.swift`。

## 语言
`Localizable.xcstrings` 包含英文、简体中文、马来文。**默认中文**（不管手机系统语言是什么）；可以在 **我 → 语言** 里切换成 English、Bahasa Melayu 或「跟随系统」，立即生效。

## 目录结构
```
AIConcept/
  App/            入口（含演示用启动参数）
  Core/           数据模型、AppStore（数据与业务逻辑）、示例数据、语言、配置
  DesignSystem/   按钮、卡片、车牌样式等通用组件
  Features/       Main、Auth、Home、Market、Auction、Records、Forms、Me
```

## 数据
目前 `AppStore` 使用内存里的示例数据（`SampleData.swift`），重启 App 后修改会丢失。接后端时，把 `AppStore` 里各方法的内容换成 API 调用即可，界面代码不用改。

上线前要修改 `Core/AppConfig.swift` 里的 WhatsApp 号码和客服邮箱。

## CI
`.github/workflows/ios.yml` 在 macOS 上编译，然后用 `scripts/screenshots.sh` 在模拟器里截取每个角色的每个页面（浅色、深色、中文、马来文），截图作为 artifact 上传。

启动参数：`-demoUser admin|agent|customer`、`-demoTab home|market|bidding|records|me`、`-demoForm sell|keep|buy|agent`、`-appLanguage en|zh-Hans|ms`。
