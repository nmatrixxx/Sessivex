# Sessivex EA 2.1 — short guide

[Română](Ghid_Scurt_RO_v2_1.md)

The EA tests a contrarian hypothesis: at the configured time, trade against the net move from an earlier session reference, then attempt to close after a fixed holding period. It does not wait for reversal confirmation.

## What it analyzes before entry

The reference is the **Open of an M1 bar**, the opening price of that minute. It is not the High, Low, Close or an average. ReferenceMode selects:

- **BROKER_SESSION_OPEN**: the first available M1 bar within the broker's calendar day, up to entry. If the instrument reopens at 01:00, its 01:00 Open is used. A closed market at midnight does not create an artificial reference.
- **NEW_YORK_OPEN**: the first available M1 bar at or after 09:30 New York, converted for that historical date, within MaxReferenceDelaySeconds, 300 seconds by default. An entry before that reference or missing valid data causes SKIP.

At entry it compares the current Bid against that Open:

| Example: reference 25,000 | Decision |
| --- | --- |
| Bid 25,200 | SELL |
| Bid 24,800 | BUY |
| Bid 25,000 | SKIP |

The path between the two prices, daily highs/lows, first-bar color, indicators, volume and confirmations are not used. Any strictly positive/negative difference can produce a signal. The chart timeframe does not change the M1 reference. Incomplete history can shift the first available bar; check data quality.

## Time, holding period and volume

EntryHour, EntryMinute and EntrySecond use **broker server time**. The default is 22:49:00; entry uses the first tick within MaxEntryDelaySeconds, 30 seconds by default. A missed entry is not recovered later. There is at most one submission per server day/symbol/magic; a rejection or uncertain result consumes that day's attempt.

HoldSeconds starts at the first actual fill. The code default is 720 seconds: a 22:49:03 fill becomes due at 23:01:03. Your current USTEC preset, copied for 2.1, uses **420 seconds**, seven minutes, with Friday disabled. Loading a preset replaces code defaults. Closing retries are spaced by at least CloseRetrySeconds, five seconds by default. Connectivity, market conditions and execution may delay the exit.

VolumeMode supports **FIXED_LOTS**, exactly FixedLots, or **BALANCE_SCALED**, balance / 1000 × LotsPer1000Balance, rounded down to the broker's volume step. At rate 1.0: balance 1000 → 1 lot; 2000 → 2 lots; 500 → 0.50 lots, if the symbol allows it. Balance is used, not equity. Invalid volume or insufficient margin causes SKIP; no forced minimum or margin-based volume reduction is applied.

**1.0 does not mean 1% risk.** There is no Stop Loss, Take Profit or defined maximum loss.

## Compact panel

**NEW YORK TIME** displays New York time with EST/EDT. **ATTACHED SINCE** displays the tracking start for this account/server/symbol/magic identity in broker time. The start and totals survive restart and reattachment. Changing symbol or magic creates a separate record.

**TOTAL PROFIT** sums positive net results of this instance's fully closed positions. **TOTAL LOSS** sums the absolute value of negative net results. They never offset each other. Example: +100, -40, +20 → profit 120 and loss 40. Each position result includes entry/exit costs, commission, swap and fees linked to that position.

**Positions you close manually are included**, even when the exit deal has magic zero or a different comment. Ownership comes from the original entry. Partial closes are included only after the position is fully closed. Floating P/L is excluded. `--` means history is unavailable, not a confirmed zero.

## Close buttons

CLOSEALLUS30, CLOSEALLUS100, CLOSEALLUS500 and CLOSEALLUS2000 request closing of Sessivex positions in their respective index group. US100 includes USTEC. **CLOSEALLINDEXORDERS** covers all four recognized groups.

The buttons include recognized Sessivex 2.1 instances on the account despite different magic numbers and custom comments. Manual positions and other robots' positions are excluded. Pending orders are not canceled. Scheduled entries remain active: an instance that has not traded today may still enter later at its configured time.

Requests are sent immediately when automated trading is available. Disconnections, rejections and partial fills leave the request queued for retry, including after restart. Instant execution is not guaranteed. Check panel status and Experts Journal if a position remains open.

New orders receive the fixed comment prefix `SXEA:` followed by the first 26 characters of TradeComment. The internal registry records the original entry deal. Old 2.0 positions with arbitrary comments are not automatically adopted by the new family buttons. Update after closing those positions.

## Operation and limits

TradeComment and MagicNumber remain the last inputs. Use different magic numbers for different instances on the same symbol. Never run 2.0 and 2.1 simultaneously with the same identity. Do not share a netting symbol with other strategies: foreign additions or reversals invalidate ownership and block closing mixed exposure. Manual reductions are allowed.

The chart uses bars, autoscroll, chart shift and no grid. Entry/exit arrows and trade levels are hidden. These settings are built into the code. The panel is created only on normal charts when ShowPanel=true. It is always disabled in backtests and optimization, including Visual Mode.

Keep Algo Trading enabled and the terminal running for exits. A stopped EA cannot execute requests. The default historical server timezone is US DST, UTC+2 in winter and UTC+3 in summer; verify the actual server, especially when changing brokers. Historical conversions support 2007 onward.

Start with Strategy Tester, Every tick based on real ticks and Visual Mode, then demo testing. Check the reference and Bid in the journal, direction, volume and holding period. Check the panel and its totals separately on a normal demo chart. Functional tests do not establish profitability. Installation and technical details are in [the specification](Specificatie_v2_1.md), currently in Romanian.

## Approved correction — 18 November 2026

The version remains **2.1**. `ShowPanel=true/false` is under `06 Panel`, before the final TradeComment and MagicNumber inputs. Default: true. On normal charts it controls visibility; hiding the panel preserves tracking and any existing close requests.

In backtests, Visual Mode, forward tests and optimization, the panel is always off regardless of ShowPanel. Panel statistics, clock updates, chart objects, button polling and auxiliary panel files are disabled. The EA also leaves tester chart styling unchanged. Extra SIGNAL/VOLUME/ENTRY_RESULT/CLOSE/FILL/SKIP diagnostics and startup banners are disabled. CTrade logs only errors in backtests and no messages in optimization. Native MT5 engine logs are controlled by MT5.

The one-second exit timer, fill-history recovery, ownership checks, close retries, instance lock and durable daily intent remain active because they are required for correct execution. Necessary backtest warnings and initialization failures remain available. Historical test evidence dated 17 November predates this correction. Test this panel on a normal/demo chart; it cannot be enabled in Strategy Tester.
