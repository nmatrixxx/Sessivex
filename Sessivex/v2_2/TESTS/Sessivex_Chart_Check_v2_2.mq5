// Normal-chart probe for an isolated MT5 profile. No trade event handlers are active.
#include <Trade/Trade.mqh>
int AuditFileOpen(const string name,const int flags)
  {
   return FileOpen(name,flags & ~FILE_COMMON);
  }
#define FileOpen AuditFileOpen
#define OnInit EngineInit
#define OnDeinit EngineDeinit
#define OnTick EngineTick
#define OnTimer EngineTimer
#define OnChartEvent EngineChartEvent
#define OnTradeTransaction EngineTradeTransaction
#include "../EA/Sessivex_EA_v2_2.mq5"
#undef FileOpen
#undef OnInit
#undef OnDeinit
#undef OnTick
#undef OnTimer
#undef OnChartEvent
#undef OnTradeTransaction

int OnInit()
  {
   if(_Period!=PERIOD_M1 && _Period!=PERIOD_M5) return INIT_FAILED;
   ChartSetInteger(0,CHART_SHOW_TRADE_HISTORY,false);
   ChartSetInteger(0,CHART_SHOW_TRADE_LEVELS,false);
   ObjectCreate(0,"REV20_old_order",OBJ_ARROW,0,TimeCurrent(),1);
   if(ObjectFind(0,"UserLine")<0) ObjectCreate(0,"UserLine",OBJ_HLINE,0,0,1);
   if(EngineInit()!=INIT_SUCCEEDED) return INIT_FAILED;
   bool history=(bool)ChartGetInteger(0,CHART_SHOW_TRADE_HISTORY);
   bool levels=(bool)ChartGetInteger(0,CHART_SHOW_TRADE_LEVELS);
   bool legacy_absent=ObjectFind(0,"REV20_old_order")<0;
   bool user_preserved=ObjectFind(0,"UserLine")>=0;
   bool ok=history && levels && legacy_absent && user_preserved;
   int f=FileOpen("SX22_chart_audit.txt",FILE_READ|FILE_WRITE|FILE_TXT|FILE_ANSI);
   if(f!=INVALID_HANDLE)
     {
      FileSeek(f,0,SEEK_END);
      FileWrite(f,StringFormat("period=%s pass=%d history=%d levels=%d legacy_absent=%d user_preserved=%d",
                                EnumToString(_Period),(int)ok,(int)history,(int)levels,(int)legacy_absent,(int)user_preserved));
      FileClose(f);
     }
   if(_Period==PERIOD_M1) ChartSetSymbolPeriod(0,_Symbol,PERIOD_M5);
   else ExpertRemove();
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason) { EngineDeinit(reason); }
