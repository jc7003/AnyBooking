# 05 時段計算

規則來源：[01 §3](01-requirements.md)。本文件定義演算法，以及**必須全部寫成 pgTAP 測試的邊界案例**。

## 1. 函式介面

```
get_available_slots(p_shop_id uuid, p_service_id uuid, p_date date) → jsonb
```

回傳：
```json
{
  "date": "2026-11-13",
  "day_status": "open",
  "slots": [
    { "starts_at": "2026-11-13T02:00:00Z", "ends_at": "2026-11-13T02:30:00Z" }
  ]
}
```

`day_status` 的值（App 依此顯示不同的提示）：

| 值 | 意義 | 客人端顯示 |
|---|---|---|
| `open` | 有可預約時段 | 時段列表 |
| `full` | 有營業，但時段都被約滿 | 「此日已額滿」 |
| `cutoff` | 有營業，但剩下的時段都已過最晚下單時間 | 「今日已截止線上預約，如需協助請傳訊息給店家」 |
| `closed` | 當天沒有營業時段，或整天請假 | 「公休」 |
| `out_of_window` | 超出可預約範圍，或日期已過 | 「尚未開放預約」 |
| `limit_reached` | 呼叫者當天已達每日上限（`slots` 照常回傳，App 顯示為灰色） | 「你已預約此店家當天的時段」 |
| `blocked` | 呼叫者被店家封鎖 | 「目前無法預約此店家」 |

另外提供月曆用的：
```
get_available_dates(p_shop_id uuid, p_service_id uuid, p_month date) → jsonb
-- 回傳該月每一天的 day_status，月曆用來標示可預約的日期
```

- `p_month` 可傳該月任一天，以該月 1 日～月底計算
- 每一天的 `day_status` 與對同一天呼叫 `get_available_slots` 的結果相同（共用同一個內部函式）
- 回傳依日期排序的陣列，不含時段：
```json
[
  { "date": "2026-11-01", "day_status": "out_of_window" },
  { "date": "2026-11-13", "day_status": "open" }
]
```

## 2. 演算法

```
輸入：shop, service, date（店家時區的日期），caller = auth.uid()
S = shop_settings, D = service.duration_minutes, tz = shop.timezone
now = now()

1. 前置檢查
   - shop 未公開、service 不存在或已下架 → 錯誤 SERVICE_NOT_AVAILABLE
   - caller 被封鎖 → day_status = blocked, slots = []
   - date < 今天(tz) 或 date > 今天(tz) + S.booking_window_months 個月 → out_of_window

2. 產生候選時段
   hours = business_hours where weekday = isodow(date)
   若 hours 為空 → closed
   for each h in hours:
     t = date + h.open_time（tz 轉成 timestamptz）
     while t + D <= date + h.close_time:
       candidates.add(t)
       t = t + 30 分鐘

3. 過濾（依序；記錄每種原因各剔除了幾個，用來決定 day_status）
   for each t in candidates:
     end   = t + D
     block = [t, ceil_to_30min(end + S.buffer_minutes))
     a. t <= now                                  → 剔除（past）
     b. 已過最晚下單時間                            → 剔除（cutoff）
          minutes_before：now > t - S.lead_time_minutes
          previous_day_at：now > (date - 1 天) + S.lead_time_prev_day_at（tz）
     c. [t, end) 與任一 time_off 重疊               → 剔除（time_off）
     d. block 與任一有效預約的 [starts_at, blocked_until) 重疊 → 剔除（taken）

4. 決定 day_status
   若有剩下的時段：
     caller 當天（tz）在此店的 pending + confirmed 數 >= 每日上限 → limit_reached
     否則 → open
   若沒有剩下的時段：
     全部因 time_off 剔除 → closed
     有因 taken 剔除      → full
     其餘（past / cutoff） → cutoff
```

### 重點
- 所有區間都是**左閉右開** `[start, end)`：10:00–10:30 和 10:30–11:00 不重疊
- **新時段的佔用範圍**要和**既有預約的佔用範圍**比較，所以新時段的緩衝也不能壓到下一筆預約的開始時間
- 既有預約的 `blocked_until` 使用**建立當時的緩衝快照**，不受之後的設定修改影響
- 緩衝可以超出打烊時間，也可以壓到請假期間；只有服務本身需要在營業時間內、且不與請假重疊
- `create_booking` 必須用**完全相同的邏輯**再驗證一次（共用同一個內部函式 `_check_slot`），最後由 exclusion constraint 擋住併發

## 3. 測試案例

### 共用前提（除非個別案例另有說明）
- 店家時區 `Asia/Taipei`
- 營業時間：週二～週六 10:00–12:00、13:00–19:00；週日、週一公休
- 設定：緩衝 10 分、最晚下單「開始前 120 分鐘」、可預約範圍 3 個月、每日上限 1 次
- 服務：剪髮 30 分、染髮 60 分
- 現在時間：**2026-11-12（四）09:00**
- 查詢日期：**2026-11-13（五）**，時間皆為台北時間

### A. 基本產生

| # | 情境 | 預期 |
|---|---|---|
| A1 | 剪髮，無任何預約 | 10:00、10:30、11:00、11:30、13:00、13:30 … 18:30，共 16 個；`open` |
| A2 | 染髮（60 分），無任何預約 | 10:00、10:30、11:00、13:00 … 18:00，共 14 個（11:30 會跨到午休，排除） |
| A3 | 查詢 11/16（一） | `closed`，0 個 |
| A4 | 剪髮 18:30 | 可預約（服務 18:30–19:00 在營業時間內；緩衝超出打烊時間沒關係） |
| A5 | 剪髮 11:30 | 可預約（緩衝跨入午休沒關係） |

### B. 與既有預約的衝突

| # | 情境 | 預期 |
|---|---|---|
| B1 | 已有剪髮 10:00（confirmed，佔用 10:00–11:00），查剪髮 | 上午只剩 11:00、11:30（10:30 的佔用 10:30–11:30 與既有重疊） |
| B2 | 已有剪髮 11:00（佔用 11:00–12:00），查剪髮 | 上午只剩 10:00（10:00 佔用 10:00–11:00，剛好不重疊） |
| B3 | 已有剪髮 11:00，查剪髮 10:30 | 不可預約：服務 10:30–11:00 雖然沒有重疊，但緩衝會壓到 11:00 |
| B4 | 同 B1，之後店家把緩衝改為 0 | 10:30 **仍不可預約**：既有預約的佔用範圍 10:00–11:00 是建立時的快照，不會因設定修改而縮短 |
| B4b | 緩衝為 0 時建立剪髮 10:00（佔用 10:00–10:30），查剪髮 | 10:30 可預約（新時段佔用 10:30–11:00，不重疊） |
| B5 | 已有 pending 預約 10:00 | 與 B1 相同，pending 也佔用時段 |
| B6 | 已有預約 10:00，狀態為 cancelled / rejected / expired | 不佔用，10:00 可預約 |
| B7 | 當天全部時段都被約滿 | `full` |

### C. 最晚下單時間

| # | 情境 | 預期 |
|---|---|---|
| C1 | 查詢今天 11/12，現在 09:00，開始前 120 分 | 10:00、10:30 剔除，11:00 起可預約 |
| C2 | 同 C1，現在 09:00:01 | 11:00 剔除（09:00:01 > 11:00 − 120 分） |
| C3 | 最晚下單 = 0（不限制），現在 10:15 | 10:00 剔除（已過），10:30 可預約 |
| C4 | 模式「前一天 21:00」，查 11/13，現在 11/12 21:00:00 | 可預約（等於截止時間，仍可下單） |
| C5 | 同 C4，現在 11/12 21:00:01 | 11/13 全部剔除，`cutoff` |
| C6 | 查今天，現在 18:45 | 全部剔除，`cutoff` |

### D. 可預約範圍

| # | 情境 | 預期 |
|---|---|---|
| D1 | 今天 11/12，範圍 3 個月，查 2027-02-12 | 可查詢（若是營業日則 `open`） |
| D2 | 同上，查 2027-02-13 | `out_of_window` |
| D3 | 今天 11/30，範圍 3 個月，查 2027-02-28 | 可查詢（月底以 PostgreSQL `date + interval '3 months'` 結果為準） |
| D4 | 查昨天 | `out_of_window` |

### E. 請假

| # | 情境 | 預期 |
|---|---|---|
| E1 | 請假 11/13 14:00–16:00，查剪髮 | 13:30 可預約（服務 13:30–14:00 不重疊）；14:00～15:30 剔除；16:00 可預約 |
| E2 | 請假 11/13 14:00–16:00，查染髮 | 13:00 可預約；13:30 剔除（服務 13:30–14:30 與請假重疊） |
| E3 | 請假 11/13 00:00 ～ 11/15 00:00 | 11/13、11/14 都是 `closed` |
| E4 | 請假只有 11/13 下午 | 上午時段正常，`open` |

### F. 每日上限與封鎖

| # | 情境 | 預期 |
|---|---|---|
| F1 | 客人 X 已有 11/13 10:00 pending | X 查 11/13 → `limit_reached`，slots 照常回傳 |
| F2 | 同 F1，客人 Y 查 11/13 | `open`，不受 X 影響 |
| F3 | 同 F1，X 查 11/14 | `open` |
| F4 | X 在 11/13 的預約已取消 | X 查 11/13 → `open` |
| F5 | 每日上限 = null（不限制），X 已有 3 筆 | `open` |
| F6 | 每日上限 1，X 在 A 店有預約，查 B 店同一天 | `open`（上限以店家為單位） |
| F7 | X 被店家封鎖 | `blocked`，slots 為空 |

### G. `create_booking` 再驗證

| # | 情境 | 預期錯誤碼 |
|---|---|---|
| G1 | 客人停在畫面上，按送出時已過最晚下單時間 | `CUTOFF_PASSED` |
| G2 | 送出時時段已被別人約走 | `SLOT_UNAVAILABLE` |
| G3 | 兩個客人同時送出同一時段 | 一個成功，另一個 `SLOT_UNAVAILABLE`（exclusion constraint 錯誤 23P01 轉換而來） |
| G4 | 傳入不在 :00/:30 的時間，例如 10:10 | `INVALID_SLOT` |
| G5 | 傳入營業時間外的時間 | `INVALID_SLOT` |
| G6 | 已達每日上限 | `DAILY_LIMIT_REACHED` |
| G7 | 服務已下架 | `SERVICE_NOT_AVAILABLE` |
| G8 | 客人預約自己的店 | `NOT_ALLOWED` |
| G9 | 成功建立 | status = pending；`expires_at = min(now + 12h, starts_at)`；快照欄位正確；`blocked_until` 正確 |
| G10 | 開始前 3 小時下單，確認期限 12 小時 | `expires_at = starts_at` |
