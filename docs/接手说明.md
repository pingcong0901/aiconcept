# AIConcept 项目接手说明（给新会话的 Claude 看）

> 更新于 2026-12-11。新会话请先完整读完本文件再动手。

## 0. 沟通规则（非常重要）
- **与用户的所有对话一律使用中文**（包括工具描述、进度说明）。用户多次因为收到英文而不满。
- commit 信息、README、文档也用中文。
- API 密钥、`.p8` 内容、Supabase `service_role` / secret key、数据库密码**绝不能出现在聊天里**，只能放 GitHub Secrets 或环境设置。Team ID 不是机密。
- 每完成一批需求：编译 → 看截图 → 合并 main → 发 TestFlight → 用中文汇报构建号。

## 1. 项目基本信息
- App：AIConcept，马来西亚车牌交易平台。运营方：AI Concept Auto Sdn Bhd；技术服务商：STELLAR TECH STUDIO。
- 仓库：`pingcong0901/aiconcept`（公开），分支 `main`。
- Bundle ID `com.aiconcept.app`，Team ID `77LZWATM28`。
- 原生 SwiftUI，iOS 17+，Observation 框架（`@Observable AppStore`，`@Environment(AppStore.self)`）。
- **只有浅色模式（白色）**。
- 三语：简体中文（默认）、English、Bahasa Melayu。App 内可切换语言，通过 `.environment(\.locale)` 生效；日期必须用 `Text(date, format:)`，不要用 `Date.formatted`（会跟随系统语言）。
- 三种角色：Admin（管理员）、Agent（代理）、Customer（客户）。五个分页：首页、商城、竞标、记录、我。

## 2. 目前状态
- 最新 TestFlight：**构建号 16**（法律文件与同意勾选）。
- 目前**没有后端**：所有数据来自 `AIConcept/Core/SampleData.swift`，保存在内存的 `AppStore` 里（结果弹窗已看记录、同意记录存在 UserDefaults）。
- **下一步任务：接入 Supabase 后端**（见第 8 节）。

## 3. CI / 发布流程
- `.github/workflows/ios.yml`：推送任何分支都会编译，并运行 `scripts/screenshots.sh` 生成截图，产物名 `screenshots`。
- `.github/workflows/testflight.yml`：推送到 main（且改动在 `AIConcept/**` 等路径）时上传 TestFlight，构建号 = `run_number + 1`。改 `docs/` 不会触发 TestFlight。
- 运行器 macos-15 + Xcode 26。偶尔出现 runner "not acquired" 失败，用 `gh api -X POST repos/pingcong0901/aiconcept/actions/runs/<id>/rerun-failed-jobs` 重跑。
- 工作方式：
  1. 新建分支 `wip-<名字>`，提交，`git -c push.negotiate=true push -u origin wip-x`。
  2. 等 iOS 运行完成，下载截图：
     `gh api repos/pingcong0901/aiconcept/actions/runs/<id>/artifacts --jq '.artifacts[]|select(.name=="screenshots")|.id'`，再 `gh api .../actions/artifacts/<id>/zip > s.zip`。
     下载地址的主机名（`productionresultssaNN.blob.core.windows.net`）每次可能不同，被拦截时用 update_environment 把该主机加进环境 STELLAR_TECH_STUDIO 的允许列表。
  3. 用 PIL 拼图后查看截图。
  4. 确认无误后 fast-forward 推到 main：`git push origin wip-x:main`。
  5. 构建号从 TestFlight job 的注释里读：`gh api repos/pingcong0901/aiconcept/check-runs/<job>/annotations --jq '.[].message' | grep 构建号`。
- 删除远程分支会 403（旧的 wip-* 远程分支可以留着）。
- commit 末尾要加会话指定的署名行（见系统提示）。

## 4. 截图启动参数（scripts/screenshots.sh）
- `shot 名称 外观 语言 用户 分页 [表单] [路由] [页面] [其他参数…]`
- 参数：`-demoUser customer|agent|admin`、`-demoTab`、`-demoForm`、`-demoRoute`、`-appLanguage`、`-skipSplash`、`-demoSplashHold YES`、`-demoWalletTouch "x,y"`、`-demoResult auctionWon|auctionLost|prizeWon|prizeLost`。
- `-demoPage`：profile、wallet、transactions、transaction、notifications、bids、signIn、register、prizeEditor、participants、orders、inviteCodes、result、keepOrder、completedOrder、invoice、legal、legalDoc、consent。
- 有 `-demoUser` 时，结果弹窗和账户同意全屏页都会关闭，避免挡住截图。

## 5. 翻译流程
- 字符串目录：`AIConcept/Localizable.xcstrings`，由脚本生成（脚本原本在临时目录，新会话里可能已丢失，需要重写一个）：
  - 源是一个 Python 字典 `"英文 key": ("中文", "马来文")`；生成 xcstrings 时 en 用 key 本身。
  - 插值规则：String 插值在 key 里写 `%@`，Int 写 `%lld`；需要换顺序时译文用 `%1$@ %2$@`。
- 新脚本也可以直接读取现有 `Localizable.xcstrings`，往里追加新 key（**不要丢掉已有的 526 个 key**）。

## 6. 已完成的功能（全部在 main）
- **商城**：车牌奖盘横幅放最上面，下面是 2×2 按钮（出售 / 寄卖 / 保管 / 购买），再往下是车牌列表（按价值从高到低）。购买页有搜索、筛选、两列网格。
- **订单号**：出售 SL、寄卖 SS、保管 MT、购买 BY，格式 `前缀-yyyyMMdd-NNNN`；竞标中标订单 WB；奖盘中奖订单 DP；发票 `INV-年份-NNNN`。
- **下单弹窗**：显示订单号和防诈骗提醒，绿色实心打勾，蓝色「完成」按钮。
- **钱包**：可按压倾斜的卡片，显示可用 / 冻结金额；冻结中的保证金列表；最近 10 笔流水；全部流水页；流水详情可导出 PDF 和打印。
- **个人资料**：头像、用户名 / ID（只读）、+60/+65 手机号、邮箱、重设密码。
- **其他页面**：首页和商城有通知铃铛；竞标页有出价记录；记录页有搜索、分段筛选、细线分隔列表；首页广告轮播。
- **启动与外观**：约 2 秒启动动画；新图标；所有筛选栏用原生分段控件。
- **登录**：邮箱、密码，右侧「忘记密码？」，下方「新用户？注册帐号」。
- **注册**：全部必填（用户名只能英文 / 数字 / _、手机号、邮箱、密码、确认密码、邀请码），另有法律同意勾选。
- **邀请码**：Admin 有两个——客户邀请码 `AICC88`、代理邀请码 `AICA88`（「我 → 管理 → 我的推荐码」）；代理的代理码也能邀请客户。
- **Admin 奖盘**：设置奖盘（车牌、人数上限、价值、开奖时间、最后参与时间、参与金额）、查看参与用户、开奖。参与奖盘时从钱包扣参与金额（用户确认过这个做法是对的）。
- **Admin 订单**：出售 / 寄卖 / 保管 / 购买各有订单列表（搜索 + 分段状态筛选）。批准按钮为绿色。
- **竞标保证金**：Admin 设置每场保证金。用户第一次出价时，可用余额要够，并冻结保证金。
  - 竞标结束未中标：解冻。
  - 中标：继续冻结，直到自动生成的 WB 中标订单被 Admin 标记完成。
  - 冻结期间不可退款。退款和参加奖盘都只能用可用余额。
- **结果弹窗**：竞标结束（中标 / 未中标）、奖盘开奖（中奖 / 未中奖），每个结果只弹一次，文案是用户指定的。
- **订单详情（Admin / 代理）**：
  - 显示订单号；照片和证件放在「提交时间」下方，点击单个文件可导出。
  - 联系按钮依次是 WhatsApp、致电、电邮、导出（整单 PDF + 原文件）。
  - WhatsApp 会带预设讯息：「您好，我是AI Concept Auto Sdn Bhd的{角色}，您可以称呼我{username}，我是来帮助您完成您的交易*{订单号}*。」中标者、中奖者的 WhatsApp 按钮也一样。
- **发票**：已完成的订单，右上角有导出收据按钮，生成纯英文、马来西亚格式的发票 PDF（`Features/Records/InvoiceRenderer.swift`）。公司资料在 `AppConfig.Company`，**现在还是示例值，等用户提供真实的 BRN、TIN、SST、地址、电话、电邮**。
- **Admin 首页**：已移除「申请（近 7 天）」图表卡片。
- **法律文件**：用户提供的三语《平台法律文件及政策汇编》全文已放进 `AIConcept/Resources/Legal/legal-{en,zh,ms}.json`（由 docx 转换；转换脚本思路：按 Heading 1 拆成文件，Heading 2 是小标题；马来文版的小标题是段首加粗的那一段）。
  - 入口：「我 → 支持 → 法律文件与政策」。显示哪个语言版本跟随 App 语言。
  - 勾选点见 `Core/Legal.swift` 的 `ConsentGroup`：注册、登录后补同意（按角色）、首次出价、充值、退款、参加奖盘、购买车牌、各类表单、Admin 新建竞标和保存奖盘。同意记录按「用户名 + 文件@版本 + 时间」存在 UserDefaults（`consentLog`），**接后端后要改存数据库**。

## 7. 用户还没回答 / 待提供的事项
- 发票公司资料（BRN、TIN、SST、地址、电话、电邮）。
- 法律文件里的【待确认】占位符。
- 法律文件里内部审阅用的部分（文件使用说明、附录 A、C、D）是否从 App 中移除。
- 钱包政策要在版本 A / B 之间选一个。
- 奖盘、保管服务按文件规定需要法律审核后才能启用。
- 「注册账号」还是「注册帐号」的用字（用户没回答）。

## 8. 下一步：接入 Supabase（用户的新账号）
用户决定用**新的 Supabase 账号**，并会在新会话中把 Supabase connector 连到新账号，让 Claude 直接操作。旧账号里的项目「星域臻旅 Stellar Elite」是另一个产品，**不要动它**。

开工前先问用户（上次问了，用户还没回答）：
1. 第一个 Admin 用哪个邮箱（密码让用户自己在 App 里设，不要在聊天里要）。
2. 注册时要不要邮箱验证（Supabase 自带的发信有频率限制，正式上线需要 SMTP）。
3. 示例数据要不要导入数据库。
4. 钱包充值是否先改成「Admin 手动入账」，之后再接支付公司（Billplz / iPay88 / Stripe 等）。

建议方案：
- 新建项目 AIConcept，区域 ap-southeast-1（新加坡）。
- 用 Supabase Auth（邮箱 + 密码）。用 `profiles` 表存用户名、手机、角色、代理码、推荐人、钱包 ID；用户名唯一，只能英文 / 数字 / _。
- 需要的表：profiles、plates、auctions、bids、deposit_holds、applications（订单）、attachments（Storage 私有桶，只有 Admin 可看）、prize_pools、prize_entries、wallet_transactions、notifications、invite_codes、consents（用户、文件、版本、时间）、result_seen。
- 所有表开启 RLS（行级权限）：客户只能看自己的数据；代理能看自己推荐来的客户订单；Admin 能看全部。
- 下面这些必须在服务器端用数据库函数（RPC）或 Edge Function 完成，客户端不能直接改余额：出价（检查保证金并冻结）、关闭竞标并生成 WB 订单、加入奖盘并扣款、开奖并生成 DP 订单号、订单号 / 发票号生成、充值 / 退款 / 入账、注册时校验邀请码并决定角色。
- iOS 端用官方 `supabase-swift`（Swift Package Manager）。只放 URL 和 anon / publishable key；**service_role key 绝不能进 App**。
- 把 `AppStore` 里各方法的内部实现换成 API 调用，界面层尽量不动；截图模式（`-demoUser`）继续使用 SampleData，方便 CI 截图。
- 记得把新项目的 `xxxx.supabase.co` 主机加进环境允许列表。

## 9. 代码地图
- `AIConcept/App/AIConceptApp.swift`：入口、启动动画、DemoPage 截图页。
- `AIConcept/Core/`：
  - `AppStore.swift`：所有业务逻辑。
  - `Models.swift`、`Wallet.swift`、`SampleData.swift`、`AppConfig.swift`（含 Company）。
  - `AppLanguage.swift`：语言设置，`AppLanguage.localized` 按 App 语言取翻译。
  - `Legal.swift`、`Formatting.swift`。
- `AIConcept/DesignSystem/`：
  - `Buttons.swift`：胶囊按钮，样式有 primary / secondary / destructive / success 绿 / accent 蓝 / inverted。
  - `Shared.swift`：OrderPlacedSheet、SearchField、SeparatedRows、通知铃铛、购买确认等。
  - `PlateView`、`Components`、`AttachmentPicker`。
- `AIConcept/Features/`：
  - Auth：登录 / 注册 / 忘记密码。
  - Market：商城、奖盘、奖盘编辑、购买页。
  - Auction：列表、详情、出价、编辑、出价记录。
  - Records：记录、订单详情、订单列表、导出、发票。
  - Wallet：钱包、流水。
  - Me：我、个人资料、推荐码 / 邀请码、用户管理、代理佣金。
  - Home：三种角色首页、广告轮播。
  - Results：中标 / 中奖弹窗。
  - Legal：法律文件阅读与同意。
  - Forms：出售 / 寄卖 / 保管 / 购买 / 代理申请表单。
  - Main：TabView。
