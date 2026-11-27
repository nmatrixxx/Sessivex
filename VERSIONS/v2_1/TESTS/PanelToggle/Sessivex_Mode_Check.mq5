// Tester-only mode audit. SimulateLive changes only the application's mode checks.
#include <Trade/Trade.mqh>
input bool SimulateLive=false;
long ModeInfo(ENUM_MQL_INFO_INTEGER property)
  {
   if(SimulateLive && (property==MQL_TESTER || property==MQL_OPTIMIZATION)) return 0;
   return MQLInfoInteger(property);
  }
int LocalFileOpen(const string name,const int flags)
  { return FileOpen(name,flags & ~FILE_COMMON); }
#define MQLInfoInteger ModeInfo
// Keep simulated-live persistence inside this test agent, never in real Common Files.
#define FileOpen LocalFileOpen
#define OnInit EngineInit
#define OnTick EngineTick
#define OnTimer EngineTimer
#define OnDeinit EngineDeinit
#include "../../EA/Sessivex_EA_v2_1.mq5"
#undef MQLInfoInteger
#undef FileOpen
#undef OnInit
#undef OnTick
#undef OnTimer
#undef OnDeinit

bool mode_pass=false;
int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER)) return INIT_FAILED;
   int rc=EngineInit();
   if(rc!=INIT_SUCCEEDED) return rc;
   bool expected=SimulateLive && ShowPanel;
   bool exists=ObjectFind(0,panel_prefix+"background")>=0;
   mode_pass=(panel_enabled==expected && exists==expected);
   if(!SimulateLive)
     {
      mode_pass=mode_pass && tester_mode && statistics_start==0 && book_test_run=="";
      CreatePanel(); UpdatePanel();
      long l=0; double d=0; string button=CloseButtonName(0);
      OnChartEvent(CHARTEVENT_OBJECT_CLICK,l,d,button);
      mode_pass=mode_pass && ObjectFind(0,panel_prefix+"background")<0;
     }
   PrintFormat("MODE_AUDIT live=%d show=%d native_optimization=%d panel=%d object=%d statistics=%I64d pass=%d",
               (int)SimulateLive,(int)ShowPanel,(int)MQLInfoInteger(MQL_OPTIMIZATION),
               (int)panel_enabled,(int)exists,(long)statistics_start,(int)mode_pass);
   return mode_pass?INIT_SUCCEEDED:INIT_FAILED;
  }
void OnTick() { TesterStop(); }
void OnTimer() { EngineTimer(); }
void OnDeinit(const int reason) { EngineDeinit(reason); }
double OnTester() { return mode_pass?1:-1; }
