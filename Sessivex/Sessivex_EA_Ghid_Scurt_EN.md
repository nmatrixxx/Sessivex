# Sessivex EA 2.0 Strategy Quick Guide

Sessivex EA tests a simple hypothesis: at a chosen time, it opens a position against the net price movement from an earlier reference and attempts to close it after a fixed holding period. If price is above the reference, it sells; if price is below it, it buys. The EA anticipates a reversal without waiting for confirmation.

[Versiunea în română](Sessivex_EA_Ghid_Scurt.md)

## Which price becomes the reference

The reference is always **Open**, the opening price of the selected M1 bar in the broker's historical data. M1 means a one-minute bar. The EA does not use the bar's High, Low, Close, or an average of its prices. The shape and colour of the first bar do not affect the signal.

ReferenceMode selects one of two alternatives:

- **BROKER_SESSION_OPEN**, the default: the Open of the first available M1 bar within the broker's current calendar day, up to the entry time. If USTEC reopens at 01:00 and that is the first bar, its Open becomes the reference. Midnight only defines the start of the search day; the instrument does not have to be open at 00:00. A bar from the previous day is never used.
- **NEW_YORK_OPEN**: the Open of the first available M1 bar at or after 09:30 New York time, converted to broker time for that date. By default, the bar may be up to 300 seconds later than this reference time. If entry is scheduled before the NY reference time or valid data is unavailable, no order is opened.

The first available bar does not prove that the history is complete. Missing bars at the beginning of the session can shift the reference. Check the data in Visual Mode.

## How it chooses BUY or SELL

At the entry time, the EA reads the current Bid from the available tick and compares it with the reference Open. Bid is the broker's current quoted selling price. The chart timeframe does not change the calculation: the reference always comes from M1 data.

**Difference = Bid at entry − reference Open.**

Hypothetical examples with a reference of 25,000:

- Bid 25,200: positive difference, so **SELL**.
- Bid 24,800: negative difference, so **BUY**.
- Bid 25,000: zero difference, so **SKIP**, with no order.

Only those two prices determine the signal, regardless of the path between them. If the instrument starts at 25,000, rises to 25,500, and reaches 25,100 before entry, the signal is still SELL: price remains above the reference even though it has fallen from its high.

The signal does not use daily highs or lows, counts of bullish or bearish bars, volume, indicators, or the direction of the last few minutes. There is no minimum movement threshold: any strictly positive or negative difference can generate a signal. The actual execution price may differ from the Bid used for the calculation because of the spread and execution conditions.

## When it enters and exits

The default entry time is **22:49:00 in the broker's server time**, configured through EntryHour, EntryMinute, and EntrySecond. The EA attempts entry on the first available tick within MaxEntryDelaySeconds, which defaults to 30 seconds. A missed entry is not caught up after that window.

At most one entry request is submitted per broker calendar day, symbol, and MagicNumber. A rejected order or an uncertain result is not resubmitted that day. Entry also requires an enabled weekday, valid reference data, valid volume and sufficient margin, trading permissions, and no position or active order that blocks entry.

**HoldSeconds=720 means 12 minutes from the first actual entry fill.** A fill at 22:49:03 has a closing deadline of 23:01:03. There is no fixed exit at 23:01:00. The one-second clock resolution may postpone the attempt to the next whole second if the fill timestamp includes milliseconds.

Exits are managed through ticks and a timer. If closing fails, the EA retries, by default with at least 5 seconds between requests. Connection loss, a closed market, or unavailable liquidity can delay closing. The configured duration does not guarantee execution time or cap the loss.

## How position size is calculated

VolumeMode offers two choices, independent of the signal direction:

- **FIXED_LOTS**: uses FixedLots exactly, default 0.10, regardless of balance. The volume must match the broker's volume step; it is not rounded automatically.
- **BALANCE_SCALED**, the default: raw lots = balance / 1000 × LotsPer1000Balance. The default value of 1.0 means 1 lot at a balance of 1,000 account-currency units, 2 lots at 2,000, and 0.50 lots at 500, before symbol constraints. Volume is recalculated before entry and also decreases when balance falls. It uses balance, not equity.

In scaled mode, volume is rounded down to the broker's volume step. If the resulting volume violates the symbol's limits or sufficient margin is unavailable, the EA skips entry. It does not force the minimum lot size or reduce volume further to fit the available margin. The inactive mode's parameter is not used.

**LotsPer1000Balance=1.0 does not mean 1% risk.** The strategy has no Stop Loss or Take Profit and defines no maximum loss per trade.

## Weekdays identification and chart

TradeMonday through TradeSunday independently control entry days using the broker's calendar. Monday–Friday are enabled by default. Exit management continues regardless of the weekday, including after midnight.

TradeComment and MagicNumber are the last two inputs. Keep the same MagicNumber, holding period, and timezone settings while the EA manages a position. On a netting account, reserve the symbol for this strategy; if exposure becomes mixed with foreign deals, the EA refuses automatic closing and requires manual intervention.

Chart settings are built into the code: bars, autoscroll, a right-side chart margin, and grid off. BUY entries are marked Lime, SELL entries Red, and the EA's exits Gold. These settings do not appear in Inputs. Algo Trading must remain enabled so the EA can also submit closing orders; removing the EA or shutting down the terminal prevents it from closing positions while it is stopped.

## Timezone and validation

Entry time is broker time, not computer time. The default configuration is BrokerDSTRule BROKER_DST_US, UTC+2 in winter and UTC+3 in summer. Verify the server's rule and historical data, especially when changing brokers. The implemented historical conversions cover 2007 onward.

Start with Every tick based on real ticks and Visual Mode: check the reference Open, the Bid logged at entry, order direction, volume, and holding time measured from the fill. Functional tests check whether the EA follows its rules; they do not establish profitability. Then compare longer periods and data not used to select the parameters, including spread, commissions, and swap. Without a Stop Loss, losses can be large.

For installation and test scenarios, see the [technical guide in Romanian](Sessivex_EA_v2_0_Ghid.md). The complete rules are in the [Romanian specification](Sessivex_EA_v2_0_Spec.md).
