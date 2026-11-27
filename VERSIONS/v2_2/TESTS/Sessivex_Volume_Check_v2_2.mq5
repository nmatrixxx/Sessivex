// Compiled into a separate, tester-only EA. Never install on a normal chart.
#include <Trade/Trade.mqh>
input int AuditCase=0; // 0 simultaneous, 1 simulated netting guard, 2 defaults
long AuditAccountInfo(ENUM_ACCOUNT_INFO_INTEGER property)
  {
   if(AuditCase==1 && property==ACCOUNT_MARGIN_MODE) return ACCOUNT_MARGIN_MODE_RETAIL_NETTING;
   return AccountInfoInteger(property);
  }
int AuditFileOpen(const string name,const int flags)
  {
   return FileOpen(name,flags & ~FILE_COMMON);
  }
#define AccountInfoInteger AuditAccountInfo
#define FileOpen AuditFileOpen
#define OnInit EngineInit
#define OnTick EngineTick
#define OnTimer EngineTimer
#define OnDeinit EngineDeinit
#include "../EA/Sessivex_EA_v2_2.mq5"
#undef AccountInfoInteger
#undef FileOpen
#undef OnInit
#undef OnTick
#undef OnTimer
#undef OnDeinit

bool reinitialized=false;
int peak_positions=0;

int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER)) return INIT_FAILED;
   return EngineInit();
  }

void OnTick()
  {
   EngineTick();
   peak_positions=MathMax(peak_positions,PositionsTotal());
   if(AuditCase==0 && !reinitialized && PositionsTotal()>=2)
     {
      reinitialized=true;
      EngineDeinit(REASON_CHARTCHANGE);
      ArrayInitialize(handled_day,0);
      ArrayInitialize(close_attempted,false);
      ArrayInitialize(last_close_attempt,0);
      int rc=EngineInit();
      Print("SX22_REINIT result=",rc," open_positions=",PositionsTotal());
      if(rc!=INIT_SUCCEEDED) TesterStop();
     }
  }

void OnTimer() { EngineTimer(); }
void OnDeinit(const int reason) { EngineDeinit(reason); }

double OnTester()
  {
   int entries[ORDER_COUNT]={},exits[ORDER_COUNT]={};
   long opened[ORDER_COUNT]={},closed[ORDER_COUNT]={};
   int reasons[ORDER_COUNT]={};
   double pnl[ORDER_COUNT]={};
   bool pass=HistorySelect(0,TimeCurrent()+86400);
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0) continue;
      long type=HistoryDealGetInteger(d,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL) continue;
      int slot=SlotForMagic((ulong)HistoryDealGetInteger(d,DEAL_MAGIC));
      if(slot<0) { pass=false; continue; }
      long when=HistoryDealGetInteger(d,DEAL_TIME_MSC);
      long entry=HistoryDealGetInteger(d,DEAL_ENTRY);
      long reason=HistoryDealGetInteger(d,DEAL_REASON);
      double volume=HistoryDealGetDouble(d,DEAL_VOLUME);
      pnl[slot]+=HistoryDealGetDouble(d,DEAL_PROFIT)+HistoryDealGetDouble(d,DEAL_COMMISSION)+
                 HistoryDealGetDouble(d,DEAL_SWAP)+HistoryDealGetDouble(d,DEAL_FEE);
      if(entry==DEAL_ENTRY_IN)
        {
         entries[slot]++;
         opened[slot]=when;
         datetime day=Midnight((datetime)(when/1000));
         datetime expected=day+orders[slot].hour*3600+orders[slot].minute*60+orders[slot].second;
         pass=pass && when>=(long)expected*1000 && when<((long)expected+MaxEntryDelaySeconds+1)*1000;
         // Order 2 uses 0.025 lots per 1000 and a 10000 deposit. The
         // USTEC 0.1 step rounds the raw 0.25 lot to 0.2.
         double expected_volume=AuditCase==0 && slot==1?0.2:orders[slot].fixed_lots;
         pass=pass && MathAbs(volume-expected_volume)<1e-8;
         if(AuditCase==0 && (slot==0 || slot==1))
           {
            ENUM_VOLUME_MODE expected_mode=(slot==1?BALANCE_SCALED:FIXED_LOTS);
            pass=pass && orders[slot].volume_mode==expected_mode;
            PrintFormat("SX22_VOLUME slot=%d mode=%s actual=%.2f expected=%.2f",slot+1,
                        EnumToString(orders[slot].volume_mode),volume,expected_volume);
           }
      }
      else if(entry==DEAL_ENTRY_OUT)
        {
         exits[slot]++;
         closed[slot]=when;
         reasons[slot]=(int)reason;
        }
      else pass=false;
      PrintFormat("SX22_DEAL slot=%d entry=%d reason=%s time_msc=%I64d volume=%.2f price=%.*f tp=%.*f",
                  slot+1,(int)entry,EnumToString((ENUM_DEAL_REASON)reason),when,volume,_Digits,
                  HistoryDealGetDouble(d,DEAL_PRICE),_Digits,HistoryDealGetDouble(d,DEAL_TP));
     }
   for(int slot=0;slot<ORDER_COUNT;slot++)
     {
      bool expected=AuditCase==0 || (AuditCase==1 && (slot==0 || slot==4));
      pass=pass && entries[slot]==(int)expected && exits[slot]==(int)expected;
      if(!expected) continue;
      long held=closed[slot]-opened[slot];
      long required=(long)orders[slot].hold*1000;
      if(orders[slot].tp_points>0) pass=pass && reasons[slot]==DEAL_REASON_TP && held<required;
      else pass=pass && reasons[slot]==DEAL_REASON_EXPERT && held>=required && held<required+3000;
     }
   pass=pass && PositionsTotal()==0 && !panel_enabled && statistics_start==0;
   if(AuditCase==0) pass=pass && peak_positions>=3 && reinitialized;
   if(AuditCase==1) pass=pass && peak_positions==1;
   if(AuditCase==2) pass=pass && peak_positions==0;
   if(AuditCase==0)
     {
      double expected_profit=0,expected_loss=0,profit=0,loss=0;
      for(int slot=0;slot<ORDER_COUNT;slot++)
        {
         expected_profit+=MathMax(0,pnl[slot]);
         expected_loss+=MathMax(0,-pnl[slot]);
        }
      // Directly audit accounting without enabling the panel or changing tester mode.
      statistics_start=Midnight((datetime)(opened[0]/1000));
      bool totals_valid=CalculatePanelTotals(profit,loss);
      bool totals_ok=totals_valid && MathAbs(profit-expected_profit)<1e-8 &&
                      MathAbs(loss-expected_loss)<1e-8;
      PrintFormat("SX22_TOTALS pass=%d profit=%.8f loss=%.8f expected_profit=%.8f expected_loss=%.8f",
                  (int)totals_ok,profit,loss,expected_profit,expected_loss);
      pass=pass && totals_ok;
     }
   PrintFormat("SX22_AUDIT case=%d pass=%d peak=%d open=%d",AuditCase,(int)pass,peak_positions,PositionsTotal());
   return pass?1:-1;
  }
