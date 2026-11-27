// Tester-only fault harness. Production source is included without changing its logic.
#include <Trade/Trade.mqh>

int RecoveryCase()
  {
   MqlDateTime d; TimeToStruct(TimeCurrent(),d);
   if(d.year!=2026 || d.mon!=11) return 0;
   switch(d.day)
     {
      case 2: return 1; // Memory restart before deadline.
      case 3: return 2; // EA stopped across deadline, then restarted overdue.
      case 4: return 3; // Three native invalid-volume close rejections.
      case 5: return 4; // Native entry rejection, then restart inside entry window.
      case 6: return 5; // Disconnected flag across deadline, restart while disconnected.
      case 9: return 6; // Three injected send-time connection errors.
      case 10: return 7; // Restart after close while entry window is still open.
      case 11: return 8; // Restart plus temporary history unavailability.
      case 12: return 9; // Restart after close, erase intent to test deal-history fallback.
     }
   return 0;
  }

int entries[10],closes[10],restarts[10],entry_fills[10],exit_fills[10],rejects[10];
int connection_errors[10],connection_blocks[10],history_blocks[10];
long first_fill[10],last_exit[10],first_request[10];
bool restarted[10],connection_seen[10],connection_restored[10],history_seen[10],history_restored[10];
bool engine_stopped=false;
int test_hold=720;

long RecoveryNow() { return (long)TimeTradeServer()*1000; }

long FaultTerminalInfoInteger(ENUM_TERMINAL_INFO_INTEGER property)
  {
   int c=RecoveryCase(); long now=RecoveryNow();
   if(c==5 && first_fill[c]>0 && property==TERMINAL_CONNECTED)
     {
      long due=first_fill[c]+(long)test_hold*1000;
      if(now>=due-10000 && now<due+30000)
        {
         connection_blocks[c]++;
         if(!connection_seen[c]) { Print("FAULT CONNECTION_FLAG down"); connection_seen[c]=true; }
         return 0;
        }
      if(connection_seen[c] && !connection_restored[c])
        { Print("FAULT CONNECTION_FLAG restored"); connection_restored[c]=true; }
     }
   return TerminalInfoInteger(property);
  }

bool FaultHistorySelectByPosition(ulong identifier)
  {
   int c=RecoveryCase(); long now=RecoveryNow();
   if(c==8 && first_fill[c]>0)
     {
      long due=first_fill[c]+(long)test_hold*1000;
      if(now>=due-10000 && now<due+20000)
        {
         history_blocks[c]++;
         if(!history_seen[c]) { Print("FAULT HISTORY unavailable"); history_seen[c]=true; }
         return false;
        }
      if(history_seen[c] && !history_restored[c])
        { Print("FAULT HISTORY restored"); history_restored[c]=true; }
     }
   return HistorySelectByPosition(identifier);
  }

class FaultTrade : public CTrade
  {
private:
   bool NativeReject(ENUM_ORDER_TYPE type,ulong position=0)
     {
      MqlTradeRequest request={};
      request.action=TRADE_ACTION_DEAL;
      request.symbol=_Symbol; request.position=position; request.magic=m_magic;
      request.type=type; request.type_filling=m_type_filling;
      request.volume=SymbolInfoDouble(_Symbol,SYMBOL_VOLUME_MIN)/2;
      request.price=SymbolInfoDouble(_Symbol,type==ORDER_TYPE_BUY?SYMBOL_ASK:SYMBOL_BID);
      ZeroMemory(m_result);
      bool sent=OrderSend(request,m_result);
      int c=RecoveryCase(); rejects[c]++;
      PrintFormat("FAULT NATIVE_REJECT case=%d sent=%d retcode=%u position=%I64u",c,(int)sent,m_result.retcode,position);
      return sent;
     }
public:
   void ResetForRestart()
     {
      ClearStructures(); m_async_mode=false; m_magic=0; m_deviation=10;
      m_type_filling=ORDER_FILLING_FOK; m_log_level=LOG_LEVEL_ALL; SetMarginMode();
     }
   bool Buy(const double volume,const string symbol=NULL,double price=0,const double sl=0,const double tp=0,const string comment="")
     {
      int c=RecoveryCase(); entries[c]++; first_request[c]=RecoveryNow();
      PrintFormat("FAULT ENTRY_REQUEST case=%d attempt=%d time=%I64d",c,entries[c],RecoveryNow());
      if(c==4) return NativeReject(ORDER_TYPE_BUY);
      return CTrade::Buy(volume,symbol,price,sl,tp,comment);
     }
   bool Sell(const double volume,const string symbol=NULL,double price=0,const double sl=0,const double tp=0,const string comment="")
     {
      int c=RecoveryCase(); entries[c]++; first_request[c]=RecoveryNow();
      PrintFormat("FAULT ENTRY_REQUEST case=%d attempt=%d time=%I64d",c,entries[c],RecoveryNow());
      if(c==4) return NativeReject(ORDER_TYPE_SELL);
      return CTrade::Sell(volume,symbol,price,sl,tp,comment);
     }
   bool PositionClose(const ulong ticket,const ulong deviation=ULONG_MAX)
     {
      int c=RecoveryCase(); closes[c]++;
      PrintFormat("FAULT CLOSE_REQUEST case=%d attempt=%d time=%I64d",c,closes[c],RecoveryNow());
      if(c==3 && closes[c]<=3)
        {
         if(!PositionSelectByTicket(ticket)) return false;
         ENUM_ORDER_TYPE side=(PositionGetInteger(POSITION_TYPE)==POSITION_TYPE_BUY?ORDER_TYPE_SELL:ORDER_TYPE_BUY);
         return NativeReject(side,ticket);
        }
      if(c==6 && closes[c]<=3)
        {
         ZeroMemory(m_result); m_result.retcode=TRADE_RETCODE_CONNECTION;
         m_result.comment="TEST injected connection failure at send";
         connection_errors[c]++;
         PrintFormat("FAULT SEND_CONNECTION case=%d retcode=%u",c,m_result.retcode);
         return false;
        }
      return CTrade::PositionClose(ticket,deviation);
     }
  };

#define CTrade FaultTrade
#define TerminalInfoInteger FaultTerminalInfoInteger
#define HistorySelectByPosition FaultHistorySelectByPosition
#define OnInit SessivexInit
#define OnDeinit SessivexDeinit
#define OnTick SessivexTick
#define OnTimer SessivexTimer
#define OnTradeTransaction SessivexTransaction
#include "../../EA/Sessivex_EA_v2_1.mq5"
#undef CTrade
#undef TerminalInfoInteger
#undef HistorySelectByPosition
#undef OnInit
#undef OnDeinit
#undef OnTick
#undef OnTimer
#undef OnTradeTransaction

void RestartMemory(int c,bool erase_intent=false)
  {
   SessivexDeinit(REASON_RECOMPILE);
   instance_file=INVALID_HANDLE; state_key=""; handled_day=0;
   last_close_attempt=0; close_attempted=false; last_warning=0;
   trade.ResetForRestart();
   int initialized=SessivexInit();
   if(erase_intent) { GlobalVariableDel(state_key); GlobalVariablesFlush(); }
   restarts[c]++; restarted[c]=true;
   PrintFormat("FAULT RESTART case=%d result=%d positions=%d now=%I64d erase_intent=%d",
               c,initialized,PositionsTotal(),RecoveryNow(),(int)erase_intent);
   if(initialized!=INIT_SUCCEEDED) { Print("FAULT_FATAL restart initialization failed"); ExpertRemove(); }
  }

bool RecoveryController()
  {
   int c=RecoveryCase(); long now=RecoveryNow();
   if(c==0) return true;
   if(c==2 && first_fill[c]>0 && !restarted[c])
     {
      if(!engine_stopped && now>=first_fill[c]+600000)
        {
         SessivexDeinit(REASON_CLOSE); instance_file=INVALID_HANDLE;
         engine_stopped=true; PrintFormat("FAULT STOP case=%d now=%I64d",c,now);
        }
      if(engine_stopped)
        {
         if(now<first_fill[c]+(long)test_hold*1000+60000) return false;
         RestartMemory(c); engine_stopped=false;
        }
     }
   if((c==1 || c==8) && first_fill[c]>0 && !restarted[c] && now>=first_fill[c]+60000)
      RestartMemory(c);
   if(c==4 && first_request[c]>0 && !restarted[c] && now>=first_request[c]+1000)
      RestartMemory(c);
   if(c==5 && first_fill[c]>0 && !restarted[c] && now>=first_fill[c]+(long)test_hold*1000+10000)
      RestartMemory(c);
   if((c==7 || c==9) && last_exit[c]>0 && !restarted[c] && now>=last_exit[c]+1000)
      RestartMemory(c,c==9);
   return true;
  }

int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER)) { Print("Recovery harness is tester-only"); return INIT_FAILED; }
   test_hold=HoldSeconds;
   int initialized=SessivexInit();
   if(initialized==INIT_SUCCEEDED && (!tester_mode || panel_enabled || statistics_start!=0 || book_test_run!="" || ObjectFind(0,panel_prefix+"background")>=0)) return INIT_FAILED;
   return initialized;
  }

void OnTick() { if(RecoveryController()) SessivexTick(); }
void OnTimer() { if(RecoveryController()) SessivexTimer(); }

void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request,const MqlTradeResult &result)
  {
   SessivexTransaction(trans,request,result);
   if(trans.type!=TRADE_TRANSACTION_DEAL_ADD || trans.symbol!=_Symbol || !HistoryDealSelect(trans.deal)) return;
   if((ulong)HistoryDealGetInteger(trans.deal,DEAL_MAGIC)!=MagicNumber) return;
   int c=RecoveryCase(); long msc=HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC);
   long entry=HistoryDealGetInteger(trans.deal,DEAL_ENTRY);
   PrintFormat("AUDIT_FILL deal=%I64u position=%I64u entry=%d time_msc=%I64d price=%.*f volume=%.8f",trans.deal,trans.position,(int)entry,msc,_Digits,HistoryDealGetDouble(trans.deal,DEAL_PRICE),HistoryDealGetDouble(trans.deal,DEAL_VOLUME));
   if(entry==DEAL_ENTRY_IN)
     { entry_fills[c]++; if(first_fill[c]==0) first_fill[c]=msc; }
   else if(entry==DEAL_ENTRY_OUT)
     {
      exit_fills[c]++; last_exit[c]=msc;
      PrintFormat("FAULT EXIT case=%d elapsed_msc=%I64d entry_msc=%I64d exit_msc=%I64d",c,msc-first_fill[c],first_fill[c],msc);
     }
  }

double OnTester()
  {
   int passed=0;
   for(int c=1;c<=9;c++)
     {
      bool ok=(entries[c]==1 && (c==4?(entry_fills[c]==0 && exit_fills[c]==0):(entry_fills[c]==1 && exit_fills[c]==1)));
      if(c==1 || c==2 || c==4 || c==5 || c==7 || c==8 || c==9) ok=ok && restarts[c]==1;
      if(c==3) ok=ok && rejects[c]==3 && closes[c]==4;
      if(c==4) ok=ok && rejects[c]==1;
      if(c==5) ok=ok && connection_blocks[c]>0;
      if(c==6) ok=ok && connection_errors[c]==3 && closes[c]==4;
      if(c==8) ok=ok && history_blocks[c]>0;
      PrintFormat("FAULT SUMMARY case=%d pass=%d entries=%d in=%d out=%d restarts=%d close_requests=%d native_rejects=%d send_errors=%d connection_blocks=%d history_blocks=%d",
                  c,(int)ok,entries[c],entry_fills[c],exit_fills[c],restarts[c],closes[c],rejects[c],connection_errors[c],connection_blocks[c],history_blocks[c]);
      if(ok) passed++;
     }
   PrintFormat("FAULT FINAL passed=%d expected=9 open_positions=%d",passed,PositionsTotal());
   return passed;
  }

void OnDeinit(const int reason) { SessivexDeinit(reason); }


