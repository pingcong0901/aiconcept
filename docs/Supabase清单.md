# AIConcept 后端（Supabase）完整清单

> 项目：AI Concept Auto Carplate（项目 ID `iindfuevwdfgnowsjose`，区域 新加坡 ap-southeast-1，免费版）
> 整理日期：2026-12-13
> 所有建表/设置都保存在仓库 `supabase/migrations/0001~0010`，推送函数在 `supabase/functions/push/`，可在新项目一键重建。

---

## 一、完成情况总览

| # | 项目 | 状态 |
|---|---|---|
| 1 | 数据库表结构（18 张表）+ 行级安全（RLS） | ✅ 已完成 |
| 2 | 文件存储（2 个 Bucket）+ 访问策略 | ✅ 已完成 |
| 3 | 业务逻辑函数（35 个）+ 触发器（6 个） | ✅ 已完成 |
| 4 | 定时任务（拍卖自动结算、即将结束提醒） | ✅ 已完成 |
| 5 | 登录注册（邮箱密码、邀请码、角色、忘记密码） | ✅ 已完成 |
| 6 | App 内注销账号（Apple 上架硬性要求） | ✅ 已完成 |
| 7 | 管理员佣金录入 | ✅ 已完成 |
| 8 | 自动通知：拍卖即将结束、新车牌上架、订单状态变更 | ✅ 已完成 |
| 9 | 手机推送（APNs，Edge Function `push`） | ✅ 后端已完成并验证；App 端随下一个构建生效 |
| 10 | 安全加固、外键索引、权限授权 | ✅ 已完成 |
| — | 升级 Supabase Pro（每日备份、不休眠、泄露密码检测） | ⏸ 待处理（等你通知） |
| — | 自定义 SMTP 发信（公司域名发重置密码邮件） | ⏸ 待处理（等你通知） |

---

## 二、数据库表（schema `public`，共 18 张，全部开启 RLS）

`!` = 必填；未标注 = 可为空。金额单位均为整数（RM）。

### 1. `profiles` 用户资料（与登录账号一对一）
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键，关联 auth.users，删账号时级联删除 |
| username ! | text | 用户名（唯一，不分大小写） |
| name ! | text | 姓名 |
| phone ! | text | 电话 |
| phone_country ! | text | malaysia / singapore |
| email ! | text | 邮箱 |
| role ! | text | customer 客户 / agent 代理 / admin 管理员 |
| agent_code | text | 代理编号 AC001…（唯一） |
| referrer_code | text | 推荐人代理编号 |
| state ! | text | 州属 |
| is_active ! | boolean | 是否启用 |
| avatar_url | text | 头像地址 |
| wallet_id ! | text | 钱包号（唯一） |
| joined_at ! | timestamptz | 注册时间 |

### 2. `admin_emails` 管理员邮箱白名单
| email ! | text | 主键。已预置 sts@developer.com，用这个邮箱注册即自动成为管理员 |
|---|---|---|

### 3. `invite_codes` 邀请码
| 字段 | 类型 | 说明 |
|---|---|---|
| code ! | text | 主键 |
| kind ! | text | customer 客户码 / agent 代理码 |
| owner_id | uuid | 归属用户 |

已预置：`AICC88`（客户）、`AICA88`（代理），归属管理员。

### 4. `plates` 车牌（在售）
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| number ! | text | 车牌号 |
| price ! | integer | 价格 |
| status ! | text | available 在售 / reserved 已预订 / sold 已售 |
| is_featured ! | boolean | 精选 |
| listed_at ! | timestamptz | 上架时间 |
| views ! | integer | 浏览次数 |
| note ! | text | 备注 |

### 5. `auctions` 拍卖
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| plate_number ! | text | 车牌号 |
| starting_price ! | integer | 起拍价 |
| increment ! | integer | 最低加价 |
| starts_at / ends_at ! | timestamptz | 开始 / 结束时间 |
| closed_manually ! | boolean | 管理员手动结束 |
| deposit ! | integer | 竞拍保证金 |
| created_at ! | timestamptz | 创建时间 |
| ending_notified ! | boolean | 是否已发"即将结束"提醒 |

### 6. `bids` 出价记录
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| auction_id ! | uuid | 拍卖（删除拍卖时级联删除） |
| user_id | uuid | 出价人（注销后置空，记录保留） |
| bidder_name ! | text | 显示名 |
| amount ! | integer | 出价 |
| placed_at ! | timestamptz | 时间 |

### 7. `deposit_holds` 保证金冻结
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| user_id ! / auction_id ! | uuid | 用户 + 拍卖（同一人同一场只冻结一次） |
| amount ! | integer | 冻结金额 |
| frozen_at ! | timestamptz | 冻结时间 |

### 8. `applications` 申请 / 订单
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| kind ! | text | sell 出售 / consign 寄卖 / keep 保留 / buy 求购 / agent 申请代理 |
| status ! | text | pending 待处理 / contacted 已联系 / approved 已批准 / rejected 已拒绝 / completed 已完成 |
| plate_number, name, phone, email, remark, state, social, referrer_code ! | text | 申请内容 |
| amount | integer | 金额 |
| user_id | uuid | 申请人 |
| created_at ! | timestamptz | 提交时间 |
| order_number | text | 订单号（唯一，自动生成，如 SL-20261213-0001） |
| auction_id | uuid | 关联拍卖（拍得订单，唯一） |
| invoice_number | text | 发票号（唯一，完成时自动生成 INV-2026-0001） |
| completed_at | timestamptz | 完成时间 |

订单号前缀：SL 出售、SS 寄卖、MT 保留、BY 求购、WB 拍得、AG 代理、DP 奖池中奖。

### 9. `attachments` 申请附件
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| application_id ! | uuid | 所属申请 |
| slot ! | text | 附件位置（身份证正反面、车主证等） |
| path ! | text | 存储路径 |
| is_pdf ! | boolean | 是否 PDF |
| file_name ! | text | 原文件名 |
| created_at ! | timestamptz | 上传时间 |

### 10. `prize_pools` 奖池
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| plate_number ! | text | 奖品车牌 |
| value ! | integer | 车牌价值 |
| capacity ! | integer | 名额 |
| base_participants ! | integer | 基础显示人数 |
| entries_count ! | integer | 实际参与人数 |
| draw_at ! | timestamptz | 开奖时间 |
| last_join_at ! | timestamptz | 截止参与时间 |
| entry_fee ! | integer | 参与费 |
| winner_entry_id / winner_user_id | uuid | 中奖记录 / 中奖人 |
| winner_code / winner_order_number | text | 中奖号码 / 中奖订单号 |
| drawn_at | timestamptz | 开奖时间（实际） |
| created_at ! | timestamptz | 创建时间 |

### 11. `prize_entries` 奖池参与记录
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| pool_id ! / user_id ! | uuid | 奖池 + 用户（每人每池限一次） |
| code ! | text | 参与号码（唯一） |
| joined_at ! | timestamptz | 参与时间 |

### 12. `wallet_transactions` 钱包流水
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| user_id ! | uuid | 用户 |
| wallet_id ! | text | 钱包号 |
| amount ! | integer | 金额（正入负出） |
| created_at ! | timestamptz | 时间 |
| from_account / to_account ! | text | 转出 / 转入方 |
| transaction_number ! | text | 交易号（唯一） |
| receipt_number ! | text | 收据号（唯一） |
| purpose ! | text | topUp 充值 / refund 退款 / prizePool 奖池 / listingFee 上架费 / deposit 保证金 / commission 佣金 / purchase 购买 |
| note ! | text | 备注 |

余额 = 流水合计（不单独存余额，防篡改）；可用余额 = 余额 − 冻结保证金。

### 13. `wallet_requests` 充值 / 退款申请（管理员审核）
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| user_id ! | uuid | 申请人 |
| kind ! | text | topUp 充值 / refund 退款 |
| amount ! | integer | 金额 |
| status ! | text | pending / approved / rejected |
| note ! | text | 备注 |
| created_at ! | timestamptz | 申请时间 |
| processed_at | timestamptz | 处理时间 |
| processed_by | uuid | 处理的管理员 |

### 14. `notifications` 站内通知
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| user_id ! | uuid | 接收人 |
| kind ! | text | auctionEnding 拍卖即将结束 / outbid 被超价 / orderUpdate 订单更新 / prizePool 奖池 / walletTopUp 钱包 / newListing 新车牌 |
| plate / order_number | text | 车牌 / 订单号 |
| amount | integer | 金额 |
| created_at ! | timestamptz | 时间 |
| is_read ! | boolean | 已读 |
| pushed_at | timestamptz | 已推送到手机的时间 |

### 15. `commissions` 代理佣金
| 字段 | 类型 | 说明 |
|---|---|---|
| id ! | uuid | 主键 |
| agent_id ! | uuid | 代理 |
| plate_number ! | text | 车牌 |
| amount ! | integer | 金额 |
| status ! | text | pending 待付 / paid 已付 |
| created_at ! | timestamptz | 录入时间 |

### 16. `consents` 条款同意记录
| 字段 | 类型 | 说明 |
|---|---|---|
| user_id ! / doc ! / version ! | uuid / text / text | 联合主键：用户 + 文件（隐私政策、条款等）+ 版本 |
| accepted_at ! | timestamptz | 同意时间 |

### 17. `counters` 编号计数器
| key ! | text | 主键（按前缀+日期） |
|---|---|---|
| value ! | integer | 当前序号（用于生成订单号、发票号等） |

### 18. `device_tokens` 手机推送设备
| 字段 | 类型 | 说明 |
|---|---|---|
| token ! | text | 主键，APNs 设备令牌 |
| user_id ! | uuid | 用户（删账号级联删除） |
| language ! | text | zh / en / ms（推送语言） |
| updated_at ! | timestamptz | 更新时间 |

App 不能直接读写此表，只能通过函数登记 / 注销。

---

## 三、文件存储（Storage Buckets）

| Bucket | 公开 | 单文件上限 | 路径规则 | 访问规则 |
|---|---|---|---|---|
| `attachments` 申请附件 | 否（私有） | 10 MB | `{用户ID}/{申请ID}/{文件名}` | 上传：只能传到自己文件夹；查看：本人 / 管理员 / 该客户的推荐代理；删除：本人或管理员 |
| `avatars` 头像 | 是 | 2 MB | `{用户ID}.jpg` | 任何人可查看；只能上传 / 修改 / 删除自己的 |

存储策略共 7 条：attachments_upload、attachments_read、attachments_delete_admin、avatars_insert、avatars_select、avatars_update、avatars_delete。

---

## 四、业务逻辑函数（35 个）

**基础工具**
- `is_admin` 是否管理员
- `my_agent_code` 当前用户代理编号
- `my_day` 马来西亚时区日期
- `next_number` 生成订单 / 交易号（前缀-年月日-流水）
- `next_invoice_number` 发票号
- `random_digits` 随机数
- `is_system` 系统内部调用判断

**钱包**
- `wallet_balance` 余额
- `frozen_amount` 冻结额
- `available_balance` 可用余额
- `record_tx` 记账
- `request_wallet` 用户申请充值 / 退款
- `process_wallet_request` 管理员批准 / 拒绝

**注册与账号**
- `handle_new_user` 注册时自动建资料、按邮箱 / 邀请码定角色、分配钱包号和代理编号
- `make_wallet_id`、`next_agent_code`
- `check_registration` 注册前检查用户名 / 邮箱 / 邀请码
- `is_agent_invite_code`
- `guard_profile_update` 防止用户自改角色 / 钱包等敏感字段
- `admin_set_role` 管理员改角色
- `promote_applicant_to_agent` 批准代理申请
- `delete_my_account` 注销账号：有余额、待审核申请、进行中订单时拒绝；管理员不可注销

**拍卖**
- `place_bid` 出价（校验加价、余额、冻结保证金、通知被超价者）
- `auction_leader` 当前领先者
- `finalize_auctions` 到期自动结算（生成拍得订单、释放保证金）
- `close_auction` 管理员手动结束
- `notify_auctions_ending` 即将结束提醒

**奖池**
- `join_prize_pool` 参与（扣费、发号码）
- `draw_prize_pool` 开奖（随机抽取、生成中奖订单）

**申请 / 订单**
- `prepare_application` 自动生成订单号
- `application_status_changed` 状态变更：自动发通知，完成时生成发票号

**通知与推送**
- `notify_new_listing` 新车牌上架通知所有用户
- `push_notification` 新通知自动推送到手机
- `register_device`、`unregister_device` 登记 / 注销推送设备

---

## 五、触发器（6 个）

| 表 | 触发器 | 作用 |
|---|---|---|
| auth.users | on_auth_user_created | 新注册 → 建立 profiles |
| profiles | guard_profile_update | 防止越权修改 |
| applications | prepare_application | 提交时生成订单号 |
| applications | application_status_changed | 状态变化 → 通知 + 发票号 |
| plates | plates_new_listing | 新车牌 → 通知全部用户 |
| notifications | notifications_push | 新通知 → 调用推送函数发到手机 |

---

## 六、定时任务（pg_cron）

| 任务 | 频率 | 作用 |
|---|---|---|
| finalize-auctions | 每分钟 | 结算到期拍卖 |
| auctions-ending | 每分钟 | 给参与者发"拍卖即将结束"提醒 |

---

## 七、Edge Function（云函数）

**`push`：手机推送**
- 由数据库自动调用（pg_net），App 不直接调用。
- 按用户语言（中文 / 英文 / 马来文）生成 6 种通知文案。
- 带角标未读数。
- 失效的设备令牌自动清除。
- 已用真实 APNs 密钥验证通过。

**Secrets（只列名称，内容不外泄）**

| 名称 | 状态 |
|---|---|
| APNS_KEY | 已设置（你设置） |
| APNS_KEY_ID | 已设置（你设置） |
| APNS_TEAM_ID | 默认 77LZWATM28 |
| APNS_BUNDLE_ID | 默认 com.aiconcept.app |
| APNS_HOST | 默认正式环境 api.push.apple.com |

---

## 八、扩展（Extensions）
- pg_cron：定时任务
- pg_net：数据库发 HTTP 请求（触发推送）
- pgcrypto、uuid-ossp：加密 / 随机 ID
- pg_stat_statements、supabase_vault：Supabase 默认

---

## 九、权限与安全设置
- 18 张表全部开启 RLS（行级安全），共 26 条策略（admin_emails、counters、device_tokens 不对 App 开放）。
  - 用户只能看到自己的资料、订单、钱包、通知。
  - 代理能看到自己推荐的客户。
  - 管理员能看全部。
- 未登录访客只能读：在售车牌、拍卖、出价、奖池。
- 所有涉及金额的操作（出价、奖池、钱包、开奖、结算）只能通过服务器函数完成，App 无法直接改余额或改记录。
- 已加外键索引（0006），提升查询速度。
- App 只使用公开的 publishable key；service_role 密钥和数据库密码不在 App 内。

---

## 十、认证（Auth）设置
- 登录方式：邮箱 + 密码。
- Confirm email（邮箱验证）：已关闭（注册即可登录）。
- 忘记密码：使用 Supabase 默认发信。
  - 免费版每小时约 2 封。
  - 自定义 SMTP 为待处理项。
- 会话：App 存于钥匙串（Keychain），自动续期。

---

## 十一、当前数据
- 用户 2 个：
  - 管理员 sts@developer.com（Stellar_Tech_Studio）
  - Apple 审核账号 fanpingcong0901@gmail.com（客户）
- 车牌 7 个：BFC 1、JDS 2、BEN 3、CCB 3、VJQ 3、WJM 5、VHG 6

---

## 十二、待处理（等你说做才做）
1. **升级 Supabase Pro**（约 USD 25 / 月）
   - 每日自动备份
   - 项目不会因 7 天无活动被暂停
   - 泄露密码检测
   - 更高额度
2. **自定义 SMTP**
   - 用公司域名邮箱发重置密码邮件
   - 解除免费发信数量限制
