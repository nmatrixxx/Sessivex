// Sessivex EA 2.2. Five independent timed entries with optional take profit.
#property strict
#property version "2.20"
#property description "Sessivex EA 2.2"
#include <Trade/Trade.mqh>
#include "Sessivex_Clock_v2_2.mqh"

enum ENUM_REFERENCE_MODE { BROKER_SESSION_OPEN=0, NEW_YORK_OPEN=1 };
enum ENUM_VOLUME_MODE { FIXED_LOTS=0, BALANCE_SCALED=1 };
input group "ORDER 1"
input bool Order1_Enabled=false;
input int Order1_EntryHour=22;
input int Order1_EntryMinute=58;
input int Order1_EntrySecond=57;
input int Order1_HoldSeconds=420;
input ENUM_VOLUME_MODE Order1_VolumeMode=FIXED_LOTS;
input double Order1_FixedLots=1.0;
input double Order1_LotsPer1000Balance=1.0;
input int Order1_TakeProfitPoints=0;

input group "ORDER 2"
input bool Order2_Enabled=false;
input int Order2_EntryHour=22;
input int Order2_EntryMinute=58;
input int Order2_EntrySecond=57;
input int Order2_HoldSeconds=420;
input ENUM_VOLUME_MODE Order2_VolumeMode=FIXED_LOTS;
input double Order2_FixedLots=1.0;
input double Order2_LotsPer1000Balance=1.0;
input int Order2_TakeProfitPoints=0;

input group "ORDER 3"
input bool Order3_Enabled=false;
input int Order3_EntryHour=22;
input int Order3_EntryMinute=58;
input int Order3_EntrySecond=57;
input int Order3_HoldSeconds=420;
input ENUM_VOLUME_MODE Order3_VolumeMode=FIXED_LOTS;
input double Order3_FixedLots=1.0;
input double Order3_LotsPer1000Balance=1.0;
input int Order3_TakeProfitPoints=0;

input group "ORDER 4"
input bool Order4_Enabled=false;
input int Order4_EntryHour=22;
input int Order4_EntryMinute=58;
input int Order4_EntrySecond=57;
input int Order4_HoldSeconds=420;
input ENUM_VOLUME_MODE Order4_VolumeMode=FIXED_LOTS;
input double Order4_FixedLots=1.0;
input double Order4_LotsPer1000Balance=1.0;
input int Order4_TakeProfitPoints=0;

input group "ORDER 5"
input bool Order5_Enabled=false;
input int Order5_EntryHour=22;
input int Order5_EntryMinute=58;
input int Order5_EntrySecond=57;
input int Order5_HoldSeconds=420;
input ENUM_VOLUME_MODE Order5_VolumeMode=FIXED_LOTS;
input double Order5_FixedLots=1.0;
input double Order5_LotsPer1000Balance=1.0;
input int Order5_TakeProfitPoints=0;

input group "Shared signal"
input ENUM_REFERENCE_MODE ReferenceMode=BROKER_SESSION_OPEN;
input int MaxEntryDelaySeconds=30;
input int MaxReferenceDelaySeconds=300;
input group "03 Broker historical timezone"
input ENUM_BROKER_DST BrokerDSTRule=BROKER_DST_US;
input int BrokerUTCOffsetWinter=2; // Whole hours east of UTC.
input int BrokerUTCOffsetSummer=3;
input group "04 Execution"
input int DeviationPoints=30;
input int CloseRetrySeconds=5;
input group "05 Trading weekdays"
input bool TradeMonday=true;
input bool TradeTuesday=true;
input bool TradeWednesday=true;
input bool TradeThursday=true;
input bool TradeFriday=true;
input bool TradeSaturday=false;
input bool TradeSunday=false;
input group "06 Panel"
input bool ShowPanel=true;
input group "07 Trade identification"
input string TradeComment="Sessivex EA";
input ulong MagicNumber=231150;

// Built-in defaults, deliberately excluded from the MT5 inputs.
const bool EnableTrading=true;
const bool ApplyChartColors=true;
const bool ApplyChartSettings=true;
const ENUM_CHART_MODE ChartMode=CHART_BARS;
const bool ChartAutoScroll=true;
const bool ChartShift=true;
const bool ShowGrid=false;

CTrade trade;
int instance_file=INVALID_HANDLE;
string state_key;
#define ORDER_COUNT 5
struct OrderSettings
  {
   bool enabled;
   int hour,minute,second,hold;
   ENUM_VOLUME_MODE volume_mode;
   double fixed_lots,balance_rate;
   int tp_points;
  };
OrderSettings orders[ORDER_COUNT];
datetime handled_day[ORDER_COUNT];
ulong last_close_attempt[ORDER_COUNT];
bool close_attempted[ORDER_COUNT];
string order_state_key[ORDER_COUNT];
bool netting_mode=false;
string netting_uncertain_key;

// Order 1 keeps the existing magic so its positions and statistics survive migration.
// Upper bytes 0x51..0x54 reserve disjoint magic namespaces for orders 2..5.
ulong OrderMagic(int slot)
  {
   if(slot==0) return MagicNumber;
   return (((ulong)(0x50+slot))<<56)|MagicNumber;
  }

int SlotForMagic(ulong magic)
  {
   for(int slot=0;slot<ORDER_COUNT;slot++)
      if(magic==OrderMagic(slot)) return slot;
   return -1;
  }

void ConfigureOrder(int slot,bool enabled,int hour,int minute,int second,int hold,
                    ENUM_VOLUME_MODE volume_mode,double fixed_lots,double balance_rate,int tp_points)
  {
   orders[slot].enabled=enabled;
   orders[slot].hour=hour;
   orders[slot].minute=minute;
   orders[slot].second=second;
   orders[slot].hold=hold;
   orders[slot].volume_mode=volume_mode;
   orders[slot].fixed_lots=fixed_lots;
   orders[slot].balance_rate=balance_rate;
   orders[slot].tp_points=tp_points;
  }

datetime last_warning=0;
bool tester_mode=false;
bool optimization_mode=false;
bool panel_enabled=false;

#include "Sessivex_Panel_v2_2.mqh"

datetime Midnight(datetime t)
  {
   MqlDateTime x; TimeToStruct(t,x);
   x.hour=0; x.min=0; x.sec=0;
   return StructToTime(x);
  }

bool IsNetting()
  {
   return netting_mode;
  }

void Warning(string message)
  {
   if(optimization_mode) return;
   datetime now=TimeCurrent();
   if(last_warning==0 || now-last_warning>=60)
     { Print("WARNING ",message); last_warning=now; }
  }

void Skip(int slot,datetime day,datetime scheduled,string reason)
  {
   handled_day[slot]=day;
   if(!tester_mode) PrintFormat("SKIP order=%d symbol=%s scheduled=%s reason=%s",slot+1,_Symbol,
                               TimeToString(scheduled,TIME_DATE|TIME_SECONDS),reason);
  }

bool AllowedDay(datetime t)
  {
   MqlDateTime x; TimeToStruct(t,x);
   switch(x.day_of_week)
     {
      case 1: return TradeMonday;
      case 2: return TradeTuesday;
      case 3: return TradeWednesday;
      case 4: return TradeThursday;
      case 5: return TradeFriday;
      case 6: return TradeSaturday;
     }
   return TradeSunday;
  }

bool TradingAllowed()
  {
   return (bool)TerminalInfoInteger(TERMINAL_CONNECTED) &&
          (bool)TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) &&
          (bool)MQLInfoInteger(MQL_TRADE_ALLOWED) &&
          (bool)AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) &&
          (bool)AccountInfoInteger(ACCOUNT_TRADE_EXPERT);
  }

bool BlockingPositionOrOrder(ulong magic)
  {
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      if(PositionGetTicket(i)==0 || PositionGetString(POSITION_SYMBOL)!=_Symbol) continue;
      if(IsNetting() || (ulong)PositionGetInteger(POSITION_MAGIC)==magic) return true;
     }
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(OrderGetTicket(i)==0 || OrderGetString(ORDER_SYMBOL)!=_Symbol) continue;
      if(IsNetting() || (ulong)OrderGetInteger(ORDER_MAGIC)==magic) return true;
     }
   return false;
  }

bool OwnOrderPending(ulong magic)
  {
   for(int i=OrdersTotal()-1;i>=0;i--)
      if(OrderGetTicket(i)!=0 && OrderGetString(ORDER_SYMBOL)==_Symbol &&
         (ulong)OrderGetInteger(ORDER_MAGIC)==magic) return true;
   return false;
  }

// Fail closed if the requested history cannot be read.
bool EnteredToday(datetime day,datetime now,ulong magic,bool &history_ok)
  {
   history_ok=HistorySelect(day,now);
   if(!history_ok) return false;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0 || HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol ||
         (ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=magic) continue;
      long side=HistoryDealGetInteger(d,DEAL_ENTRY);
      if(side==DEAL_ENTRY_IN || side==DEAL_ENTRY_INOUT) return true;
     }
   return false;
  }

bool Reference(datetime scheduled,datetime now,double &price,datetime &bar_time,string &reason)
  {
   datetime target=Midnight(scheduled);
   if(ReferenceMode==NEW_YORK_OPEN)
     {
      if(!NYOpenServer(scheduled,BrokerDSTRule,BrokerUTCOffsetWinter,
                       BrokerUTCOffsetSummer,target))
        { reason="unsupported historical year or ambiguous server date"; return false; }
      if(scheduled<target)
        { reason="scheduled entry precedes New York open"; return false; }
     }
   datetime end=now;
   if(ReferenceMode==NEW_YORK_OPEN && end>target+MaxReferenceDelaySeconds)
      end=target+MaxReferenceDelaySeconds;
   if(end>=Midnight(target)+86400) end=Midnight(target)+86399;
   MqlRates rates[];
   int n=CopyRates(_Symbol,PERIOD_M1,target,end,rates);
   if(n<=0)
     {
      reason=(ReferenceMode==NEW_YORK_OPEN?"missing M1 reference within NY delay":"no M1 bars in current broker day");
      return false;
     }
   // CopyRates writes the oldest bar first in physical memory.
   bar_time=rates[0].time;
   price=rates[0].open;
   if(bar_time<target || (ReferenceMode==NEW_YORK_OPEN && bar_time>target+MaxReferenceDelaySeconds) ||
      bar_time>now || price<=0)
     { reason="invalid or distant M1 reference"; return false; }
   return true;
  }

// Recover the first real fill and audit ownership. Never close a mixed netting position.
bool PositionEntry(ulong identifier,ulong magic,long &first_msc)
  {
   if(!HistorySelectByPosition(identifier)) return false;
   first_msc=0;
   bool foreign=false;
   ulong first_order=0;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0) return false;
      long type=HistoryDealGetInteger(d,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL) continue;
      long entry=HistoryDealGetInteger(d,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_INOUT) foreign=true;
      if(entry==DEAL_ENTRY_IN)
        {
         ulong deal_order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
         if(first_order==0) first_order=deal_order;
         if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=magic || deal_order!=first_order) foreign=true;
         long t=HistoryDealGetInteger(d,DEAL_TIME_MSC);
         if(first_msc==0 || t<first_msc) first_msc=t;
        }
     }
   if(IsNetting() && foreign)
     { Warning("mixed netting position detected; automatic close refused, manual intervention required"); return false; }
   return first_msc>0;
  }

void ManageExits()
  {
   if(PositionsTotal()==0) return;
   datetime now=TimeTradeServer();
   if(now<=0) now=TimeCurrent();
   // Tester time can advance by days in a few wall-clock seconds.
   ulong monotonic=tester_mode?(ulong)now*1000:GetTickCount64();
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || PositionGetString(POSITION_SYMBOL)!=_Symbol) continue;
      ulong magic=(ulong)PositionGetInteger(POSITION_MAGIC);
      int slot=SlotForMagic(magic);
      if(slot<0) continue;
      if(close_attempted[slot] && monotonic-last_close_attempt[slot]<(ulong)CloseRetrySeconds*1000) continue;
      if(OwnOrderPending(magic)) continue;
      int hold=orders[slot].hold;
      ulong identifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      if(!tester_mode && PanelClosePending(identifier)) continue;
      long entry_msc=0;
      if(!PositionEntry(identifier,magic,entry_msc))
        { Warning("entry history unavailable or ownership unsafe; close deferred"); continue; }
      // The first fill is authoritative, not the request or EA startup time.
      datetime entry_early=0,entry_late=0,now_early=0,now_late=0;
      if(!ServerUTCBounds((datetime)(entry_msc/1000),BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer,entry_early,entry_late) ||
         !ServerUTCBounds(now,BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer,now_early,now_late))
        { Warning("nonexistent DST timestamp; automatic close deferred"); continue; }
      if(entry_early!=entry_late || now_early!=now_late)
         Warning("repeated DST hour; conservative elapsed time can delay closing by one offset change");
      long elapsed=((long)now_early-(long)entry_late)*1000-entry_msc%1000;
      if(elapsed<(long)hold*1000) continue;
      if(!TradingAllowed()) { Warning("position overdue; automated trading unavailable"); continue; }
      if(!trade.SetTypeFillingBySymbol(_Symbol)) { Warning("close filling policy unavailable"); continue; }
      if(!PositionSelectByTicket(ticket) || (ulong)PositionGetInteger(POSITION_IDENTIFIER)!=identifier) continue;
      close_attempted[slot]=true;
      last_close_attempt[slot]=monotonic;
      trade.SetExpertMagicNumber(magic);
      bool sent=trade.PositionClose(ticket,(ulong)DeviationPoints);
      uint rc=trade.ResultRetcode();
      if(!tester_mode)
        {
         datetime due_utc=entry_late+(datetime)(((long)hold*1000+entry_msc%1000+999)/1000);
         datetime due=due_utc+BrokerOffset(due_utc,BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer)*3600;
         PrintFormat("CLOSE ticket=%I64u first_fill=%s due=%s attempt=%s delay_seconds=%I64d sent=%d retcode=%u %s",
                     ticket,TimeToString((datetime)(entry_msc/1000),TIME_DATE|TIME_SECONDS),
                     TimeToString(due,TIME_DATE|TIME_SECONDS),
                     TimeToString(now,TIME_DATE|TIME_SECONDS),(elapsed-(long)hold*1000)/1000,
                     (int)sent,rc,trade.ResultRetcodeDescription());
        }
      if(!sent || (rc!=TRADE_RETCODE_DONE && rc!=TRADE_RETCODE_DONE_PARTIAL && rc!=TRADE_RETCODE_PLACED))
         Warning("close rejected; controlled retry remains active");
     }
  }

double BalanceLots(double balance,double rate,double step)
  {
   if(!MathIsValidNumber(balance) || !MathIsValidNumber(rate) || !MathIsValidNumber(step) ||
      balance<=0 || rate<=0 || step<=0) return 0;
   double units=(balance/1000.0)*rate/step;
   if(!MathIsValidNumber(units)) return 0;
   return NormalizeDouble(MathFloor(units+1e-9)*step,8);
  }

// Submit native broker TP with the entry request. Snap away from entry to a tradable price.
bool BuildTakeProfit(bool buy,const MqlTick &tick,int points,double &tp)
  {
   tp=0.0;
   if(points==0) return true;
   double tick_size=SymbolInfoDouble(_Symbol,SYMBOL_TRADE_TICK_SIZE);
   long allowed=SymbolInfoInteger(_Symbol,SYMBOL_ORDER_MODE);
   if(tick_size<=0 || _Point<=0 || (allowed & SYMBOL_ORDER_TP)==0) return false;
   double distance=(double)points*_Point;
   double raw=buy?tick.ask+distance:tick.bid-distance;
   double units=raw/tick_size;
   tp=NormalizeDouble((buy?MathCeil(units-1e-8):MathFloor(units+1e-8))*tick_size,_Digits);
   double from_close=buy?tp-tick.bid:tick.ask-tp;
   double minimum=(double)SymbolInfoInteger(_Symbol,SYMBOL_TRADE_STOPS_LEVEL)*_Point;
   return MathIsValidNumber(tp) && tp>0 && from_close>0 && from_close+tick_size*1e-8>=minimum;
  }

void TryOrder(int slot,const MqlTick &tick,datetime day,datetime scheduled,int year)
  {
   ulong magic=OrderMagic(slot);
   datetime now=tick.time;
   if(year<2007) { Skip(slot,day,scheduled,"historical timezone rules supported from 2007 onward"); return; }
   if(now>scheduled+MaxEntryDelaySeconds) { Skip(slot,day,scheduled,"entry window expired"); return; }
   if(!AllowedDay(scheduled)) { Skip(slot,day,scheduled,"weekday disabled"); return; }
   if(!EnableTrading) { Skip(slot,day,scheduled,"EnableTrading is false"); return; }
   if(GlobalVariableCheck(order_state_key[slot]) && GlobalVariableGet(order_state_key[slot])>=(double)day)
     { Skip(slot,day,scheduled,"durable daily order intent already exists"); return; }
   if(IsNetting() && GlobalVariableCheck(netting_uncertain_key) && GlobalVariableGet(netting_uncertain_key)>=(double)day)
     { Skip(slot,day,scheduled,"previous netting entry outcome uncertain"); return; }
   bool history_ok=false;
   if(EnteredToday(day,now,magic,history_ok)) { Skip(slot,day,scheduled,"entry deal already exists today"); return; }
   if(!history_ok) { Skip(slot,day,scheduled,"daily deal history unavailable"); return; }
   if(BlockingPositionOrOrder(magic)) { Skip(slot,day,scheduled,"position or active order blocks entry"); return; }
   if(!TradingAllowed()) { Skip(slot,day,scheduled,"automated trading unavailable"); return; }
   double min_lot=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double max_lot=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double balance=AccountInfoDouble(ACCOUNT_BALANCE);
   double lots=(orders[slot].volume_mode==FIXED_LOTS?orders[slot].fixed_lots:BalanceLots(balance,orders[slot].balance_rate,step));
   if(step<=0 || lots<=0 || lots<min_lot || lots>max_lot ||
      MathAbs(lots/step-MathRound(lots/step))>1e-7)
     { Skip(slot,day,scheduled,"selected volume violates symbol min/max/step; no forced minimum or maximum"); return; }
   double reference=0; datetime bar_time=0; string reason;
   if(!Reference(scheduled,now,reference,bar_time,reason)) { Skip(slot,day,scheduled,reason); return; }
   if(tick.bid==reference) { Skip(slot,day,scheduled,"Bid equals reference"); return; }
   bool buy=tick.bid<reference;
   ENUM_ORDER_TYPE type=buy?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   long mode=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE);
   if(mode==SYMBOL_TRADE_MODE_DISABLED || mode==SYMBOL_TRADE_MODE_CLOSEONLY ||
      (buy && mode==SYMBOL_TRADE_MODE_SHORTONLY) || (!buy && mode==SYMBOL_TRADE_MODE_LONGONLY))
     { Skip(slot,day,scheduled,"symbol trade direction unavailable"); return; }
   if(!trade.SetTypeFillingBySymbol(_Symbol)) { Skip(slot,day,scheduled,"unsupported order filling policy"); return; }
   double margin=0;
   if(!OrderCalcMargin(type,_Symbol,lots,buy?tick.ask:tick.bid,margin) ||
      margin>AccountInfoDouble(ACCOUNT_MARGIN_FREE))
     { Skip(slot,day,scheduled,"margin calculation failed or insufficient free margin"); return; }
   double tp=0.0;
   if(!BuildTakeProfit(buy,tick,orders[slot].tp_points,tp))
     { Skip(slot,day,scheduled,"take profit violates symbol trading rules"); return; }
   if(IsNetting() && BlockingPositionOrOrder(magic))
     { Skip(slot,day,scheduled,"symbol became occupied during preparation"); return; }
   // History requests may take time: do not send an entry after its permitted window.
   datetime before_send=TimeTradeServer();
   if(before_send>scheduled+MaxEntryDelaySeconds || before_send<scheduled)
     { Skip(slot,day,scheduled,"entry window elapsed during preparation"); return; }
   // Persist BEFORE sending. A crash/timeout must not create a second daily entry.
   // Conservative: even a rejection consumes this day's single submission attempt.
   if(GlobalVariableSet(order_state_key[slot],(double)day)==0) { Skip(slot,day,scheduled,"cannot persist order intent"); return; }
   GlobalVariablesFlush();
   handled_day[slot]=day;
   if(!tester_mode) PrintFormat("SIGNAL order=%d symbol=%s mode=%s reference_time=%s reference=%.*f Bid=%.*f side=%s lots=%.8f scheduled=%s quote=%s",
               slot+1,_Symbol,EnumToString(ReferenceMode),TimeToString(bar_time,TIME_DATE|TIME_SECONDS),
               _Digits,reference,_Digits,tick.bid,buy?"BUY":"SELL",lots,
               TimeToString(scheduled,TIME_DATE|TIME_SECONDS),TimeToString(now,TIME_DATE|TIME_SECONDS));
   if(!tester_mode) PrintFormat("VOLUME balance=%.2f currency=%s lots_per_1000=%.8f step=%.8f lots=%.8f",balance,
               AccountInfoString(ACCOUNT_CURRENCY),orders[slot].balance_rate,step,lots);
   if(!tester_mode) PrintFormat("VOLUME_MODE order=%d mode=%s fixed_lots=%.8f",slot+1,EnumToString(orders[slot].volume_mode),orders[slot].fixed_lots);
   trade.SetExpertMagicNumber(magic);
   bool sent=buy?trade.Buy(lots,_Symbol,0,0,tp,FamilyComment()):trade.Sell(lots,_Symbol,0,0,tp,FamilyComment());
   uint rc=trade.ResultRetcode();
   if(IsNetting() && (rc==TRADE_RETCODE_TIMEOUT || rc==TRADE_RETCODE_CONNECTION || rc==0))
     {
      // An unconfirmed fill could arrive later. Prevent any other slot from adding to it.
      if(GlobalVariableSet(netting_uncertain_key,(double)day)==0)
        {
         for(int n=0;n<ORDER_COUNT;n++) handled_day[n]=day;
         Warning("cannot persist uncertain netting outcome");
        }
      else GlobalVariablesFlush();
     }
   if(!tester_mode) PrintFormat("ENTRY_RESULT sent=%d retcode=%u %s order=%I64u deal=%I64u",
               (int)sent,rc,trade.ResultRetcodeDescription(),trade.ResultOrder(),trade.ResultDeal());
   if(!sent || (rc!=TRADE_RETCODE_DONE && rc!=TRADE_RETCODE_DONE_PARTIAL && rc!=TRADE_RETCODE_PLACED))
      Warning("ENTRY rejected or uncertain; no resubmission today. Check terminal history.");
  }

void TryEntry()
  {
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol,tick) || tick.bid<=0 || tick.ask<=0) return;
   MqlDateTime date;
   TimeToStruct(tick.time,date);
   datetime day=tick.time-date.hour*3600-date.min*60-date.sec;
   for(int slot=0;slot<ORDER_COUNT;slot++)
     {
      if(!orders[slot].enabled || handled_day[slot]==day) continue;
      datetime scheduled=day+orders[slot].hour*3600+orders[slot].minute*60+orders[slot].second;
      if(tick.time<scheduled) continue;
      // Another slot's synchronous request may have changed the current quote.
      MqlTick current;
      if(!SymbolInfoTick(_Symbol,current) || current.bid<=0 || current.ask<=0 ||
         current.time<scheduled || current.time>=day+86400) continue;
      TryOrder(slot,current,day,scheduled,date.year);
     }
  }

void SetColors()
  {
   ChartSetInteger(0,CHART_COLOR_BACKGROUND,clrBlack);
   ChartSetInteger(0,CHART_COLOR_FOREGROUND,clrWhite);
   ChartSetInteger(0,CHART_COLOR_CHART_UP,clrLime);
   ChartSetInteger(0,CHART_COLOR_CHART_DOWN,clrRed);
   ChartSetInteger(0,CHART_COLOR_CANDLE_BULL,clrBlack);
   ChartSetInteger(0,CHART_COLOR_CANDLE_BEAR,clrWhite);
   ChartSetInteger(0,CHART_COLOR_CHART_LINE,clrLime);
   ChartSetInteger(0,CHART_COLOR_VOLUME,clrLimeGreen);
   ChartSetInteger(0,CHART_COLOR_BID,clrLightSlateGray);
   ChartSetInteger(0,CHART_COLOR_ASK,clrRed);
   ChartSetInteger(0,CHART_COLOR_GRID,clrLightSlateGray);
   ChartRedraw();
  }

void SetChartSettings()
  {
   ChartSetInteger(0,CHART_MODE,ChartMode);
   ChartSetInteger(0,CHART_AUTOSCROLL,ChartAutoScroll);
   ChartSetInteger(0,CHART_SHIFT,ChartShift);
   ChartSetInteger(0,CHART_SHOW_GRID,ShowGrid);
   ChartRedraw();
  }

int OnInit()
  {
   optimization_mode=(bool)MQLInfoInteger(MQL_OPTIMIZATION);
   tester_mode=(bool)MQLInfoInteger(MQL_TESTER) || optimization_mode;
   panel_enabled=ShowPanel && !tester_mode;
   netting_mode=AccountInfoInteger(ACCOUNT_MARGIN_MODE)!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
   if(MaxEntryDelaySeconds<0 || MaxEntryDelaySeconds>86399 || MaxReferenceDelaySeconds<0 ||
      MaxReferenceDelaySeconds>86399 ||
      MagicNumber==0 || MagicNumber>0x00FFFFFFFFFFFFFF || DeviationPoints<0 || CloseRetrySeconds<1 ||
      BrokerUTCOffsetWinter<-12 || BrokerUTCOffsetWinter>14 ||
      BrokerUTCOffsetSummer<-12 || BrokerUTCOffsetSummer>14 ||
      ReferenceMode<BROKER_SESSION_OPEN || ReferenceMode>NEW_YORK_OPEN ||
      BrokerDSTRule<BROKER_DST_FIXED || BrokerDSTRule>BROKER_DST_EU)
      return INIT_PARAMETERS_INCORRECT;
   ConfigureOrder(0, Order1_Enabled, Order1_EntryHour, Order1_EntryMinute, Order1_EntrySecond, Order1_HoldSeconds, Order1_VolumeMode, Order1_FixedLots, Order1_LotsPer1000Balance, Order1_TakeProfitPoints);
   ConfigureOrder(1, Order2_Enabled, Order2_EntryHour, Order2_EntryMinute, Order2_EntrySecond, Order2_HoldSeconds, Order2_VolumeMode, Order2_FixedLots, Order2_LotsPer1000Balance, Order2_TakeProfitPoints);
   ConfigureOrder(2, Order3_Enabled, Order3_EntryHour, Order3_EntryMinute, Order3_EntrySecond, Order3_HoldSeconds, Order3_VolumeMode, Order3_FixedLots, Order3_LotsPer1000Balance, Order3_TakeProfitPoints);
   ConfigureOrder(3, Order4_Enabled, Order4_EntryHour, Order4_EntryMinute, Order4_EntrySecond, Order4_HoldSeconds, Order4_VolumeMode, Order4_FixedLots, Order4_LotsPer1000Balance, Order4_TakeProfitPoints);
   ConfigureOrder(4, Order5_Enabled, Order5_EntryHour, Order5_EntryMinute, Order5_EntrySecond, Order5_HoldSeconds, Order5_VolumeMode, Order5_FixedLots, Order5_LotsPer1000Balance, Order5_TakeProfitPoints);
   for(int slot=0;slot<ORDER_COUNT;slot++)
     {
      if(orders[slot].hour<0 || orders[slot].hour>23 || orders[slot].minute<0 || orders[slot].minute>59 ||
         orders[slot].second<0 || orders[slot].second>59 || orders[slot].hold<=0 || orders[slot].tp_points<0 ||
         orders[slot].volume_mode<FIXED_LOTS || orders[slot].volume_mode>BALANCE_SCALED ||
         (orders[slot].volume_mode==FIXED_LOTS && (!MathIsValidNumber(orders[slot].fixed_lots) || orders[slot].fixed_lots<=0)) ||
         (orders[slot].volume_mode==BALANCE_SCALED && (!MathIsValidNumber(orders[slot].balance_rate) || orders[slot].balance_rate<=0)))
         return INIT_PARAMETERS_INCORRECT;
     }
   // Hash only server/symbol; account and magic remain explicit in the key.
   uint hash=2166136261;
   string identity=AccountInfoString(ACCOUNT_SERVER)+"|"+_Symbol;
   for(int i=0;i<StringLen(identity);i++) hash=(hash^(uint)StringGetCharacter(identity,i))*16777619;
   state_key=StringFormat("REV20_%I64d_%I64u_%08X",AccountInfoInteger(ACCOUNT_LOGIN),MagicNumber,hash);
   for(int slot=0;slot<ORDER_COUNT;slot++)
      order_state_key[slot]=slot==0?state_key:state_key+"_O"+IntegerToString(slot+1);
   netting_uncertain_key=StringFormat("SX22_NET_%I64d_%08X",AccountInfoInteger(ACCOUNT_LOGIN),hash);
   // Exclusive terminal-sandbox file prevents concurrent instances with the same identity.
   instance_file=FileOpen(state_key+".lock",FILE_READ|FILE_WRITE|FILE_BIN);
   if(instance_file==INVALID_HANDLE)
     { Print("INIT refused: duplicate EA identity or instance lock unavailable"); return INIT_FAILED; }
   trade.SetExpertMagicNumber(MagicNumber);
   trade.SetDeviationInPoints((ulong)DeviationPoints);
   trade.SetAsyncMode(false);
   trade.LogLevel(optimization_mode?LOG_LEVEL_NO:LOG_LEVEL_ERRORS);
   if(!tester_mode && !InitializeStatistics()) { Print("INIT refused: statistics start unavailable"); return INIT_FAILED; }
   if(!EventSetTimer(1)) return INIT_FAILED;
   if(!tester_mode)
     {
      if(ApplyChartColors) SetColors();
      if(ApplyChartSettings) SetChartSettings();
      CleanTradeMarks();
      if(panel_enabled)
        {
         if(!CreatePanel()) { Print("INIT refused: panel objects unavailable"); return INIT_FAILED; }
         UpdatePanel();
        }
     }
   if(!tester_mode) PrintFormat("Sessivex EA 2.2 ready symbol=%s reference=%s; one entry attempt per enabled order and server day",
                               _Symbol,EnumToString(ReferenceMode));
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(!tester_mode) ObjectsDeleteAll(0,panel_prefix);
   if(instance_file!=INVALID_HANDLE) FileClose(instance_file);
  }

void OnTick()
  {
   // Pending close requests remain active on live charts even when the panel is hidden.
   if(!tester_mode) ProcessPanelClosures();
   ManageExits(); TryEntry();
  }
void OnTimer()
  {
   if(!tester_mode) ProcessPanelClosures();
   ManageExits();
   if(panel_enabled) UpdatePanel();
  }

void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request,const MqlTradeResult &result)
  {
   if(tester_mode) return;
   if(panel_enabled) statistics_dirty=true;
   if(trans.type!=TRADE_TRANSACTION_DEAL_ADD || !HistoryDealSelect(trans.deal)) return;
   if(TaggedOpening(trans.deal))
      RegisterOpening((ulong)HistoryDealGetInteger(trans.deal,DEAL_POSITION_ID),trans.deal);
   if(trans.symbol!=_Symbol) return;
   if(SlotForMagic((ulong)HistoryDealGetInteger(trans.deal,DEAL_MAGIC))<0) return;
   PrintFormat("FILL deal=%I64u position=%I64u entry=%d time_msc=%I64d price=%.*f volume=%.8f",
               trans.deal,trans.position,(int)HistoryDealGetInteger(trans.deal,DEAL_ENTRY),
               HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC),_Digits,
               HistoryDealGetDouble(trans.deal,DEAL_PRICE),HistoryDealGetDouble(trans.deal,DEAL_VOLUME));
  }
