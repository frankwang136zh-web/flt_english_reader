# 本地埋点与阅读漏斗

这是作业用的本地可验证实现，没有外部分析服务，也不发送 HTTP。入口为「我的 → 埋点与阅读漏斗」。

## 架构

```text
阅读页 / 收藏按钮 / App启动
  → AnalyticsService（冻结身份、生成随机 event_id、校验参数）
  → reader_analytics.db / event_queue（串行异步落盘）
  → 单个批量 Worker（每2秒检查，每批20条）
  → 本地模拟接收端 received_events（event_id 主键去重）
  → 调试页面 / SQLite 查询
```

埋点数据库独立于用户业务数据库，不改变现有阅读记录和收藏表的语义。模拟接收成功后才删除队列；接收事务和确认删除分开执行，因此进程在两者之间终止时会重传，由接收表主键去重。队列没有 uploading 状态，不需要恢复锁租约。

失败按 2、4、8、16…秒退避，最长5分钟。冷启动和恢复前台会尝试补报到期事件；「立即上报 / 重试」跳过退避等待。离线开关是可控模拟，不依赖设备联网状态。此版本采用确定性退避，未加随机抖动，便于演示和测试。

## 公共参数

| 字段 | 规则 |
| --- | --- |
| event_id | 必填，128位随机标识，重传保持原值 |
| event_name | 必填，snake_case，枚举约束 |
| schema_version | 必填，目前为1 |
| device_id | 必填，SharedPreferences 保存的安装级随机标识 |
| user_id | 字段必有，游客为 null |
| session_id | 必填，冷启动、账号切换、后台达到30分钟时更换 |
| app_version | 必填，默认1.0.0+1，发布改版时同步或通过 APP_VERSION 注入 |
| platform | 必填，Flutter 当前平台 |
| ts | 必填，事件发生时 UTC 毫秒时间 |
| properties | 必填，业务参数对象 |

公共参数在采集时冻结。上传旧事件不会替换成当前用户。阅读访问也持有身份快照，账号切换前的最后一段时长仍归旧身份。没有采集选中的原始文本、邮箱、密码或 AI 返回正文。

## 事件字典

以下业务参数为必填；阅读相关事件还会附带 source。当前暂不需要额外选填字段。

| 事件 | 触发 | 必填业务参数 |
| --- | --- | --- |
| app_open | 冷启动 | launch_type=cold_start |
| article_open | 当前文章实际激活，路由入场完成 | article_id、reading_id、source |
| read_engaged | 本次访问有效时长首次达到10秒 | article_id、reading_id、active_duration_ms |
| read_duration | 每15秒检查点、暂停、退出 | article_id、reading_id、duration_ms、end_reason |
| read_depth | 首次跨过25/50/75/90/100% | article_id、reading_id、depth_percent |
| word_lookup | 用户选词后点击翻译 | article_id、reading_id、selection_type（word/phrase） |
| article_collect | 文章收藏/取消持久化成功 | article_id、action（add/remove） |
| article_finish | 本次访问有效时长≥30秒且正文最大深度≥90% | article_id、reading_id、active_duration_ms、max_depth、finish_rule_version=1 |

source 为 home / favorites / readingHistory / newWordsNotebook；独立使用阅读组件时为 unknown。

## 统计口径

- 漏斗：打开 → 有效阅读满10秒 → 读完。按 reading_id 关联并去重，后一步必须具有前一步，时间顺序不能倒置。展示本机全部已接收历史，包含所有账号和游客；不是按用户去重的转化率。
- 阅读访问：离开文章、切换到另一篇文章后再次回来视为新访问。短暂后台或弹窗暂停后继续沿用；后台达到30分钟换会话并开始新访问。PageView 预加载邻页不算打开。
- 有效阅读：前台 resumed、当前文章激活、当前路由可见且入场转场完成。弹窗和其他路由遮挡时暂停。以 Stopwatch 单调时间累计，不依赖系统时间差。
- 挂机限制：60秒没有阅读滚动或取词交互后暂停；恢复滚动或取词后继续。它是可解释的阅读估计，不等于认知阅读时间。
- 深度：按正文第一段起点至最后一段底部计算，以可阅读视口底部位置作为进度，排除封面、标题、测验入口与底部留白。短文可一屏达到100%，但仍须满足30秒才能读完。恢复到历史位置可贡献深度，不表示本次逐字读过前文。
- 时长事件上报增量，不重复累计。强杀最多可能丢失最后一个15秒检查点内尚未持久化的时长；异步数据库写入也可能被强杀中断。
- 读完事件与业务 reading_records.has_finished 独立：后者保留现有产品逻辑，漏斗严格使用此文的30秒+90%口径。

## 五分钟演示

1. 正常启动，进入一篇文章后立即返回。漏斗只有打开次数增加。
2. 再打开一篇，前台阅读超过10秒。滚动到正文底部，继续停留到累计30秒，然后返回。漏斗增加一次打开、一次有效阅读和一次读完。
3. 「我的 → 埋点与阅读漏斗」查看三步计数、转化率和近期阅读时长；点事件查看完整 JSON。
4. 选择「模拟离线」，返回阅读页面制造事件。调试页可见队列积压、重试次数与下次重试时间。正常退出并重新打开 App 后，队列仍在，默认恢复正常模拟接收，到期后补报。
5. 或在队列非空时选择「接收后丢响应」，点击立即上报。收到失败结果，但接收数据已入表；再次手动重试，待上报清空，已接收数不会重复增加。自动 Worker 也可能先消费这次故障，以上报日志为准。

模拟模式仅保存在内存，重启默认正常。未提供伪造漏斗数据的按钮，所有面板数字来自真实本地采集。

## 分析查询及示例输出

打开桌面可访问的数据库副本后可用 `sqlite3 reader_analytics.db` 执行；移动端无需导出，调试页已执行前两项查询。下列数字均为示例，不是实际测量结果。

### 1. 阅读漏斗

```sql
WITH readings AS (
  SELECT reading_id,
    MIN(CASE WHEN event_name='article_open' THEN ts END) opened,
    MIN(CASE WHEN event_name='read_engaged' THEN ts END) engaged,
    MIN(CASE WHEN event_name='article_finish' THEN ts END) finished
  FROM received_events WHERE reading_id IS NOT NULL GROUP BY reading_id
)
SELECT COUNT(opened) opens,
  COALESCE(SUM(CASE WHEN engaged >= opened THEN 1 ELSE 0 END),0) engaged,
  COALESCE(SUM(CASE WHEN engaged >= opened AND finished >= engaged THEN 1 ELSE 0 END),0) finishes
FROM readings;
```

```text
opens | engaged | finishes
10    | 6       | 3
打开→有效阅读：60.0%；打开→读完：30.0%；有效阅读→读完：50.0%。
```

### 2. 近7日每日阅读时长（北京时间）

```sql
SELECT date(ts/1000,'unixepoch','+8 hours') day,
  ROUND(SUM(duration_ms)/60000.0,2) minutes
FROM received_events
WHERE event_name='read_duration'
  AND date(ts/1000,'unixepoch','+8 hours') BETWEEN
      date('now','+8 hours','-6 days') AND date('now','+8 hours')
GROUP BY day ORDER BY day DESC;
```

```text
day        | minutes
2026-12-07 | 3.25
2026-12-06 | 5.50
```

无事件的日期不显示。跨午夜的检查点时长归到事件提交日，最多偏移一个检查点。

### 3. 阅读访问时长分布

```sql
WITH durations AS (
  SELECT reading_id,SUM(duration_ms) ms FROM received_events
  WHERE event_name='read_duration' GROUP BY reading_id
)
SELECT CASE WHEN ms<10000 THEN '<10s'
            WHEN ms<30000 THEN '10–29s'
            ELSE '>=30s' END duration_bucket,
       COUNT(*) readings
FROM durations GROUP BY duration_bucket;
```

```text
duration_bucket | readings
<10s            | 4
10–29s          | 3
>=30s           | 3
```

只统计有已接收时长片段的访问，尚未提交时长或0秒退出的访问不在分布中。

## 验证与边界

`flutter test test/analytics_test.dart` 覆盖队列重启恢复、响应丢失后的幂等、退避等待、漏斗关联、时长增量、后台与挂机排除、预加载、身份快照和会话切分。

此版本刻意不覆盖完整评分清单中的列表可见曝光、分享、词典命中来源、真实网络接收端、服务端用户统计及生产级容量/留存管理；后续可在相同模型下扩展。本地接收事件暂不自动清理，上传日志仅保留最近50条。APP_VERSION 使用示例：

```bash
flutter run --dart-define=APP_VERSION=1.0.0+1
```
