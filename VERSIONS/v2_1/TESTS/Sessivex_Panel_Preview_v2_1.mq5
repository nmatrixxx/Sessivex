// UI capture only. No production entry/exit handlers are called.
#define OnInit UnusedInit
#define OnDeinit UnusedDeinit
#define OnTick UnusedTick
#define OnTimer UnusedTimer
#define OnChartEvent UnusedChartEvent
#include "../EA/Sessivex_EA_v2_1.mq5"
#undef OnInit
#undef OnDeinit
#undef OnTick
#undef OnTimer
#undef OnChartEvent

int preview_ticks=0;
int OnInit()
  {
   statistics_start=TimeTradeServer();
   SetColors(); SetChartSettings(); CleanTradeMarks();
   if(!CreatePanel()) return INIT_FAILED;
   EventSetTimer(1);
   return INIT_SUCCEEDED;
  }
void OnTick() { }
void OnTimer()
  {
   UpdatePanel();
   ObjectSetString(0,panel_prefix+"profit",OBJPROP_TEXT,"+1240.50 USD");
   ObjectSetString(0,panel_prefix+"loss",OBJPROP_TEXT,"385.20 USD");
   ObjectSetString(0,panel_prefix+"status",OBJPROP_TEXT,"UI TEST - SAMPLE VALUES - TRADING DISABLED");
   ChartRedraw();
   preview_ticks++;
   if(preview_ticks==4)
     {
      bool ok=ChartScreenShot(0,"Sessivex_v2_1_panel_native.png",1100,700,ALIGN_LEFT);
      PrintFormat("UI_PREVIEW screenshot=%d error=%d",(int)ok,GetLastError());
     }
  }
void OnDeinit(const int reason) { EventKillTimer(); ObjectsDeleteAll(0,panel_prefix); }
