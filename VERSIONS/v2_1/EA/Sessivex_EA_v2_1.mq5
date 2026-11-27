// Sessivex EA 2.1. Fixed or balance-proportional lots, no SL/TP.
#property strict
#property version "2.10"
#property description "Sessivex EA 2.1"
#include <Trade/Trade.mqh>
#include "Sessivex_Clock_v2_1.mqh"

enum ENUM_REFERENCE_MODE { BROKER_SESSION_OPEN=0, NEW_YORK_OPEN=1 };
enum ENUM_VOLUME_MODE { FIXED_LOTS=0, BALANCE_SCALED=1 };
input group "01 Entry and exit"
input int EntryHour=22;
input int EntryMinute=49;
input int EntrySecond=0;
input int HoldSeconds=720;
input ENUM_REFERENCE_MODE ReferenceMode=BROKER_SESSION_OPEN;
input int MaxEntryDelaySeconds=30;
input int MaxReferenceDelaySeconds=300;
input group "02 Volume"
input ENUM_VOLUME_MODE VolumeMode=BALANCE_SCALED;
input double FixedLots=0.10;
input double LotsPer1000Balance=1.0;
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
datetime handled_day=0;
ulong last_close_attempt=0;
bool close_attempted=false;
datetime last_warning=0;
bool tester_mode=false;
bool optimization_mode=false;
bool panel_enabled=false;

#include "Sessivex_Panel_v2_1.mqh"

datetime Midnight(datetime t)
  {
   MqlDateTime x; TimeToStruct(t,x);
   x.hour=0; x.min=0; x.sec=0;
   return StructToTime(x);
  }

bool IsNetting()
  {
   return AccountInfoInteger(ACCOUNT_MARGIN_MODE)!=ACCOUNT_MARGIN_MODE_RETAIL_HEDGING;
  }

void Warning(string message)
  {
   if(optimization_mode) return;
   datetime now=TimeCurrent();
   if(last_warning==0 || now-last_warning>=60)
     { Print("WARNING ",message); last_warning=now; }
  }

void Skip(datetime day,string reason)
  {
   handled_day=day;
   if(!tester_mode) PrintFormat("SKIP symbol=%s scheduled=%s reason=%s",_Symbol,
               TimeToString(day+EntryHour*3600+EntryMinute*60+EntrySecond,TIME_DATE|TIME_SECONDS),reason);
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

bool BlockingPositionOrOrder()
  {
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      if(PositionGetTicket(i)==0 || PositionGetString(POSITION_SYMBOL)!=_Symbol) continue;
      if(IsNetting() || (ulong)PositionGetInteger(POSITION_MAGIC)==MagicNumber) return true;
     }
   for(int i=OrdersTotal()-1;i>=0;i--)
     {
      if(OrderGetTicket(i)==0 || OrderGetString(ORDER_SYMBOL)!=_Symbol) continue;
      if(IsNetting() || (ulong)OrderGetInteger(ORDER_MAGIC)==MagicNumber) return true;
     }
   return false;
  }

bool OwnOrderPending()
  {
   for(int i=OrdersTotal()-1;i>=0;i--)
      if(OrderGetTicket(i)!=0 && OrderGetString(ORDER_SYMBOL)==_Symbol &&
         (ulong)OrderGetInteger(ORDER_MAGIC)==MagicNumber) return true;
   return false;
  }

// Fail closed if the requested history cannot be read.
bool EnteredToday(datetime day,datetime now,bool &history_ok)
  {
   history_ok=HistorySelect(day,now);
   if(!history_ok) return false;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0 || HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol ||
         (ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=MagicNumber) continue;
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
bool PositionEntry(ulong identifier,long &first_msc)
  {
   if(!HistorySelectByPosition(identifier)) return false;
   first_msc=0;
   bool foreign=false;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      long type=HistoryDealGetInteger(d,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL) continue;
      long entry=HistoryDealGetInteger(d,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_INOUT || (entry==DEAL_ENTRY_IN &&
         (ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=MagicNumber)) foreign=true;
      if(HistoryDealGetInteger(d,DEAL_ENTRY)==DEAL_ENTRY_IN)
        {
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
   datetime now=TimeTradeServer();
   if(now<=0) now=TimeCurrent();
   // Tester time can advance by days in a few wall-clock seconds.
   ulong monotonic=MQLInfoInteger(MQL_TESTER)?(ulong)now*1000:GetTickCount64();
   if(close_attempted && monotonic-last_close_attempt<(ulong)CloseRetrySeconds*1000) return;
   if(OwnOrderPending()) return;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0 || PositionGetString(POSITION_SYMBOL)!=_Symbol ||
         (ulong)PositionGetInteger(POSITION_MAGIC)!=MagicNumber) continue;
      ulong identifier=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      if(!tester_mode && PanelClosePending(identifier)) continue;
      long entry_msc=0;
      if(!PositionEntry(identifier,entry_msc))
        { Warning("entry history unavailable or ownership unsafe; close deferred"); continue; }
      // The first fill is authoritative, not the request or EA startup time.
      datetime entry_early=0,entry_late=0,now_early=0,now_late=0;
      if(!ServerUTCBounds((datetime)(entry_msc/1000),BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer,entry_early,entry_late) ||
         !ServerUTCBounds(now,BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer,now_early,now_late))
        { Warning("nonexistent DST timestamp; automatic close deferred"); continue; }
      if(entry_early!=entry_late || now_early!=now_late)
         Warning("repeated DST hour; conservative elapsed time can delay closing by one offset change");
      long elapsed=((long)now_early-(long)entry_late)*1000-entry_msc%1000;
      if(elapsed<(long)HoldSeconds*1000) continue;
      if(!TradingAllowed()) { Warning("position overdue; automated trading unavailable"); continue; }
      if(!trade.SetTypeFillingBySymbol(_Symbol)) { Warning("close filling policy unavailable"); continue; }
      close_attempted=true;
      last_close_attempt=monotonic;
      bool sent=trade.PositionClose(ticket,(ulong)DeviationPoints);
      uint rc=trade.ResultRetcode();
      if(!tester_mode)
        {
         datetime due_utc=entry_late+(datetime)(((long)HoldSeconds*1000+entry_msc%1000+999)/1000);
         datetime due=due_utc+BrokerOffset(due_utc,BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer)*3600;
         PrintFormat("CLOSE ticket=%I64u first_fill=%s due=%s attempt=%s delay_seconds=%I64d sent=%d retcode=%u %s",
                     ticket,TimeToString((datetime)(entry_msc/1000),TIME_DATE|TIME_SECONDS),
                     TimeToString(due,TIME_DATE|TIME_SECONDS),
                     TimeToString(now,TIME_DATE|TIME_SECONDS),(elapsed-(long)HoldSeconds*1000)/1000,
                     (int)sent,rc,trade.ResultRetcodeDescription());
        }
      if(!sent || (rc!=TRADE_RETCODE_DONE && rc!=TRADE_RETCODE_DONE_PARTIAL && rc!=TRADE_RETCODE_PLACED))
         Warning("close rejected; controlled retry remains active");
      // Serialize close requests, including partial fills and exchange accepted orders.
      return;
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

void TryEntry()
  {
   MqlTick tick;
   if(!SymbolInfoTick(_Symbol,tick) || tick.bid<=0 || tick.ask<=0) return;
   datetime now=tick.time;
   datetime day=Midnight(now);
   MqlDateTime date; TimeToStruct(now,date);
   if(date.year<2007) { if(handled_day!=day) Skip(day,"historical timezone rules supported from 2007 onward"); return; }
   datetime scheduled=day+EntryHour*3600+EntryMinute*60+EntrySecond;
   if(now<scheduled || handled_day==day) return;
   if(now>scheduled+MaxEntryDelaySeconds) { Skip(day,"entry window expired"); return; }
   if(!AllowedDay(scheduled)) { Skip(day,"weekday disabled"); return; }
   if(!EnableTrading) { Skip(day,"EnableTrading is false"); return; }
   if(GlobalVariableCheck(state_key) && GlobalVariableGet(state_key)>=(double)day)
     { Skip(day,"durable daily order intent already exists"); return; }
   bool history_ok=false;
   if(EnteredToday(day,now,history_ok)) { Skip(day,"entry deal already exists today"); return; }
   if(!history_ok) { Skip(day,"daily deal history unavailable"); return; }
   if(BlockingPositionOrOrder()) { Skip(day,"position or active order blocks entry"); return; }
   if(!TradingAllowed()) { Skip(day,"automated trading unavailable"); return; }
   double min_lot=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN);
   double max_lot=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MAX);
   double step=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_STEP);
   double balance=AccountInfoDouble(ACCOUNT_BALANCE);
   double lots=(VolumeMode==FIXED_LOTS?FixedLots:BalanceLots(balance,LotsPer1000Balance,step));
   if(step<=0 || lots<=0 || lots<min_lot || lots>max_lot ||
      MathAbs(lots/step-MathRound(lots/step))>1e-7)
     { Skip(day,"selected volume violates symbol min/max/step; no forced minimum or maximum"); return; }
   double reference=0; datetime bar_time=0; string reason;
   if(!Reference(scheduled,now,reference,bar_time,reason)) { Skip(day,reason); return; }
   if(tick.bid==reference) { Skip(day,"Bid equals reference"); return; }
   bool buy=tick.bid<reference;
   ENUM_ORDER_TYPE type=buy?ORDER_TYPE_BUY:ORDER_TYPE_SELL;
   long mode=SymbolInfoInteger(_Symbol,SYMBOL_TRADE_MODE);
   if(mode==SYMBOL_TRADE_MODE_DISABLED || mode==SYMBOL_TRADE_MODE_CLOSEONLY ||
      (buy && mode==SYMBOL_TRADE_MODE_SHORTONLY) || (!buy && mode==SYMBOL_TRADE_MODE_LONGONLY))
     { Skip(day,"symbol trade direction unavailable"); return; }
   if(!trade.SetTypeFillingBySymbol(_Symbol)) { Skip(day,"unsupported order filling policy"); return; }
   double margin=0;
   if(!OrderCalcMargin(type,_Symbol,lots,buy?tick.ask:tick.bid,margin) ||
      margin>AccountInfoDouble(ACCOUNT_MARGIN_FREE))
     { Skip(day,"margin calculation failed or insufficient free margin"); return; }
   // History requests may take time: do not send an entry after its permitted window.
   datetime before_send=TimeTradeServer();
   if(before_send>scheduled+MaxEntryDelaySeconds || before_send<scheduled)
     { Skip(day,"entry window elapsed during preparation"); return; }
   // Persist BEFORE sending. A crash/timeout must not create a second daily entry.
   // Conservative: even a rejection consumes this day's single submission attempt.
   if(GlobalVariableSet(state_key,(double)day)==0) { Skip(day,"cannot persist order intent"); return; }
   GlobalVariablesFlush();
   handled_day=day;
   if(!tester_mode) PrintFormat("SIGNAL symbol=%s mode=%s reference_time=%s reference=%.*f Bid=%.*f side=%s lots=%.8f scheduled=%s quote=%s",
               _Symbol,EnumToString(ReferenceMode),TimeToString(bar_time,TIME_DATE|TIME_SECONDS),
               _Digits,reference,_Digits,tick.bid,buy?"BUY":"SELL",lots,
               TimeToString(scheduled,TIME_DATE|TIME_SECONDS),TimeToString(now,TIME_DATE|TIME_SECONDS));
   if(!tester_mode) PrintFormat("VOLUME balance=%.2f currency=%s lots_per_1000=%.8f step=%.8f lots=%.8f",balance,
               AccountInfoString(ACCOUNT_CURRENCY),LotsPer1000Balance,step,lots);
   if(!tester_mode) PrintFormat("VOLUME_MODE mode=%s fixed_lots=%.8f",EnumToString(VolumeMode),FixedLots);
   bool sent=buy?trade.Buy(lots,_Symbol,0,0,0,FamilyComment()):trade.Sell(lots,_Symbol,0,0,0,FamilyComment());
   uint rc=trade.ResultRetcode();
   if(!tester_mode) PrintFormat("ENTRY_RESULT sent=%d retcode=%u %s order=%I64u deal=%I64u",
               (int)sent,rc,trade.ResultRetcodeDescription(),trade.ResultOrder(),trade.ResultDeal());
   if(!sent || (rc!=TRADE_RETCODE_DONE && rc!=TRADE_RETCODE_DONE_PARTIAL && rc!=TRADE_RETCODE_PLACED))
      Warning("ENTRY rejected or uncertain; no resubmission today. Check terminal history.");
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
   if(EntryHour<0 || EntryHour>23 || EntryMinute<0 || EntryMinute>59 || EntrySecond<0 || EntrySecond>59 || HoldSeconds<=0 ||
      MaxEntryDelaySeconds<0 || MaxEntryDelaySeconds>86399 || MaxReferenceDelaySeconds<0 ||
      MaxReferenceDelaySeconds>86399 || VolumeMode<FIXED_LOTS || VolumeMode>BALANCE_SCALED ||
      (VolumeMode==FIXED_LOTS && (!MathIsValidNumber(FixedLots) || FixedLots<=0)) ||
      (VolumeMode==BALANCE_SCALED && (!MathIsValidNumber(LotsPer1000Balance) || LotsPer1000Balance<=0)) ||
      MagicNumber==0 || DeviationPoints<0 || CloseRetrySeconds<1 ||
      BrokerUTCOffsetWinter<-12 || BrokerUTCOffsetWinter>14 ||
      BrokerUTCOffsetSummer<-12 || BrokerUTCOffsetSummer>14 ||
      ReferenceMode<BROKER_SESSION_OPEN || ReferenceMode>NEW_YORK_OPEN ||
      BrokerDSTRule<BROKER_DST_FIXED || BrokerDSTRule>BROKER_DST_EU)
      return INIT_PARAMETERS_INCORRECT;
   // Hash only server/symbol; account and magic remain explicit in the key.
   uint hash=2166136261;
   string identity=AccountInfoString(ACCOUNT_SERVER)+"|"+_Symbol;
   for(int i=0;i<StringLen(identity);i++) hash=(hash^(uint)StringGetCharacter(identity,i))*16777619;
   state_key=StringFormat("REV20_%I64d_%I64u_%08X",AccountInfoInteger(ACCOUNT_LOGIN),MagicNumber,hash);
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
   if(!tester_mode) PrintFormat("Sessivex EA 2.1 ready symbol=%s entry=%02d:%02d:%02d hold=%d mode=%s brokerDST=%s UTCwinter=%d UTCsummer=%d",
               _Symbol,EntryHour,EntryMinute,EntrySecond,HoldSeconds,EnumToString(ReferenceMode),EnumToString(BrokerDSTRule),
               BrokerUTCOffsetWinter,BrokerUTCOffsetSummer);
   if(!tester_mode) Print("No SL/TP. One submission per day, no entry retry.");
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
   if((ulong)HistoryDealGetInteger(trans.deal,DEAL_MAGIC)!=MagicNumber) return;
   PrintFormat("FILL deal=%I64u position=%I64u entry=%d time_msc=%I64d price=%.*f volume=%.8f",
               trans.deal,trans.position,(int)HistoryDealGetInteger(trans.deal,DEAL_ENTRY),
               HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC),_Digits,
               HistoryDealGetDouble(trans.deal,DEAL_PRICE),HistoryDealGetDouble(trans.deal,DEAL_VOLUME));
  }
