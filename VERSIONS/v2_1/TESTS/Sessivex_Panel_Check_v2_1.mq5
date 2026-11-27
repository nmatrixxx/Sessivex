// Native MT5 integration test. Never runs on a demo/live chart.
#include <Trade/Trade.mqh>
bool test_disconnected=false;
int test_reject=0;
int test_partial=0;
long TestTerminalInfoInteger(ENUM_TERMINAL_INFO_INTEGER property)
  {
   if(property==TERMINAL_CONNECTED && test_disconnected) return 0;
   return TerminalInfoInteger(property);
  }
class TestTrade : public CTrade
  {
public:
   bool PositionClose(const ulong ticket,const ulong deviation=ULONG_MAX)
     {
      if(test_reject>0)
        {
         test_reject--; ZeroMemory(m_result); m_result.retcode=TRADE_RETCODE_CONNECTION;
         Print("PANEL_TEST injected close rejection 10031"); return false;
        }
      if(test_partial>0)
        {
         test_partial--;
         return CTrade::PositionClosePartial(ticket,0.1,deviation);
        }
      return CTrade::PositionClose(ticket,deviation);
     }
  };
CTrade manual_trade;
#define CTrade TestTrade
#define TerminalInfoInteger TestTerminalInfoInteger
#define OnInit SessivexInit
#define OnDeinit SessivexDeinit
#define OnTick SessivexTick
#define OnTimer SessivexTimer
#define OnTradeTransaction SessivexTransaction
#define OnChartEvent SessivexChartEvent
#include "../EA/Sessivex_EA_v2_1.mq5"
#undef CTrade
#undef TerminalInfoInteger
#undef OnInit
#undef OnDeinit
#undef OnTick
#undef OnTimer
#undef OnTradeTransaction
#undef OnChartEvent

int stage=0,passed=0,test_failed=0;
datetime stage_at=0,since_before=0;
ulong own_ticket=0,other_ticket=0,foreign_ticket=0,own_id=0,other_id=0;
ulong pending_ticket=0;
double expected_profit=0,expected_loss=0;
bool completed=false;

void Check(bool ok,string label)
  {
   if(ok) passed++; else test_failed++;
   PrintFormat("PANEL_TEST %s %s",ok?"PASS":"FAIL",label);
  }

ulong FindTicket(ulong magic)
  {
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong t=PositionGetTicket(i);
      if(t!=0 && PositionGetString(POSITION_SYMBOL)==_Symbol && (ulong)PositionGetInteger(POSITION_MAGIC)==magic) return t;
     }
   return 0;
  }

double IndependentNet(ulong id)
  {
   if(!HistorySelectByPosition(id)) { Check(false,"independent ledger available"); return 0; }
   double net=0;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      net+=HistoryDealGetDouble(d,DEAL_PROFIT)+HistoryDealGetDouble(d,DEAL_COMMISSION)+
           HistoryDealGetDouble(d,DEAL_SWAP)+HistoryDealGetDouble(d,DEAL_FEE);
     }
   return net;
  }

int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER)) return INIT_FAILED;
   if(IsNetting()) { Print("PANEL_TEST needs hedging for multi-instance fixture"); return INIT_FAILED; }
   int rc=SessivexInit();
   if(rc!=INIT_SUCCEEDED) return rc;
   since_before=statistics_start;
   double p=0,l=0;
   ClassifyClosedResult(100,p,l); ClassifyClosedResult(-40,p,l); ClassifyClosedResult(20,p,l);
   Check(p==120 && l==40,"separate profit/loss; loss is positive magnitude");
   Check(IndexGroupFromName("USTEC")==2 && IndexGroupFromName("m.NAS100.cash")==2,"US100 aliases");
   Check(IndexGroupFromName("US30.cash")==1 && IndexGroupFromName("US500")==3 &&
         IndexGroupFromName("US2000")==4 && IndexGroupFromName("US300")==0,"index mapping and digit boundary");
   // Verify only the EA's legacy arrows are removed.
   ObjectCreate(0,"REV20_231150_test",OBJ_ARROW,0,TimeCurrent(),1);
   ObjectCreate(0,"user_line",OBJ_HLINE,0,0,1);
   CleanTradeMarks();
   Check(ObjectFind(0,"REV20_231150_test")<0 && ObjectFind(0,"user_line")>=0,"marker cleanup preserves user drawings");
   Check(!ChartGetInteger(0,CHART_SHOW_GRID) && !ChartGetInteger(0,CHART_SHOW_TRADE_HISTORY) &&
         !ChartGetInteger(0,CHART_SHOW_TRADE_LEVELS),"grid/history/levels off");
   Check(ObjectGetString(0,CloseButtonName(0),OBJPROP_TEXT)=="CLOSEALLINDEXORDERS","compact panel buttons exist");
   manual_trade.SetAsyncMode(false); manual_trade.SetTypeFillingBySymbol(_Symbol);
   return INIT_SUCCEEDED;
  }

void OnTick()
  {
   if(completed) return;
   datetime now=TimeCurrent();
   if(stage_at!=0 && now-stage_at<10) return;
   stage_at=now;
   if(stage==0)
     {
      manual_trade.SetExpertMagicNumber(MagicNumber);
      Check(manual_trade.Buy(0.2,_Symbol,0,0,0,FamilyComment()),"open own fixture");
      own_ticket=FindTicket(MagicNumber);
      if(PositionSelectByTicket(own_ticket)) own_id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      manual_trade.SetExpertMagicNumber(MagicNumber+17);
      Check(manual_trade.Sell(0.1,_Symbol,0,0,0,"SXEA:Other chart custom comment"),"open other instance fixture");
      other_ticket=FindTicket(MagicNumber+17);
      if(PositionSelectByTicket(other_ticket)) other_id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      manual_trade.SetExpertMagicNumber(MagicNumber+99);
      Check(manual_trade.Buy(0.1,_Symbol,0,0,0,"Different robot"),"open foreign fixture");
      foreign_ticket=FindTicket(MagicNumber+99);
      MqlTick quote; SymbolInfoTick(_Symbol,quote);
      Check(manual_trade.BuyLimit(0.1,NormalizeDouble(quote.bid-1000,_Digits),_Symbol,0,0,ORDER_TIME_GTC,0,"Different robot pending"),"create pending order fixture");
      pending_ticket=manual_trade.ResultOrder();
      stage++;
     }
   else if(stage==1)
     {
      manual_trade.SetExpertMagicNumber(0);
      Check(manual_trade.PositionClosePartial(own_ticket,0.1),"manual partial close magic zero");
      double p,l;
      Check(CalculatePanelTotals(p,l) && p==0 && l==0,"partial and floating positions excluded");
      stage++;
     }
   else if(stage==2)
     {
      manual_trade.SetExpertMagicNumber(0);
      Check(manual_trade.PositionClose(own_ticket),"manual full close magic zero");
      double net=IndependentNet(own_id);
      expected_profit=net>0?net:0; expected_loss=net<0?-net:0;
      double p,l;
      Check(CalculatePanelTotals(p,l) && MathAbs(p-expected_profit)<1e-8 &&
            MathAbs(l-expected_loss)<1e-8,"manual full close includes entry/exit costs; other instance excluded");
      Check(HistorySelectByPosition(own_id),"manual history available");
      bool manual_exit=false;
      for(int i=0;i<HistoryDealsTotal();i++)
        {
         ulong d=HistoryDealGetTicket(i);
         if(HistoryDealGetInteger(d,DEAL_ENTRY)==DEAL_ENTRY_OUT && HistoryDealGetInteger(d,DEAL_MAGIC)==0) manual_exit=true;
        }
      Check(manual_exit,"exit really has magic zero");
      // Reset runtime state, preserving native files, positions, deals and daily intent.
      SessivexDeinit(REASON_PARAMETERS);
      statistics_start=0; total_profit=0; total_loss=0; statistics_valid=false; statistics_dirty=true;
      instance_file=INVALID_HANDLE;
      Check(SessivexInit()==INIT_SUCCEEDED && statistics_start==since_before,"restart restores attached-since timestamp");
      Check(MathAbs(total_profit-expected_profit)<1e-8 && MathAbs(total_loss-expected_loss)<1e-8,"restart restores totals");
      stage++;
     }
   else if(stage==3)
     {
      test_disconnected=true;
      ObjectSetInteger(0,CloseButtonName(1),OBJPROP_STATE,true);
      PollTesterPanelButtons();
      Check(!ObjectGetInteger(0,CloseButtonName(1),OBJPROP_STATE),"visual tester button polling resets state");
      Check(!PanelClosePending(other_id),"US30 button excludes USTEC");
      long lp=0; double dp=0;
      string button=CloseButtonName(2); SessivexChartEvent(CHARTEVENT_OBJECT_CLICK,lp,dp,button);
      Check(PositionSelectByTicket(other_ticket) && PanelClosePending(other_id),"button queues other magic while disconnected");
      Check(PositionSelectByTicket(foreign_ticket),"foreign position untouched by button");
      SessivexDeinit(REASON_PARAMETERS); instance_file=INVALID_HANDLE; statistics_start=0;
      Check(SessivexInit()==INIT_SUCCEEDED && PanelClosePending(other_id),"queued close survives restart");
      test_disconnected=false; test_reject=1;
      ProcessPanelClosures();
      Check(test_reject==0 && PositionSelectByTicket(other_ticket) && PanelClosePending(other_id),"rejected request remains queued");
      ProcessPanelClosures();
      Check(PositionSelectByTicket(other_ticket),"immediate retry throttled");
      stage++;
     }
   else if(stage==4)
     {
      ProcessPanelClosures();
      Check(!PositionSelectByTicket(other_ticket) && !PanelClosePending(other_id),"retry closes other instance after reconnect/rejection");
      Check(PositionSelectByTicket(foreign_ticket),"foreign position survives retry");
      double p,l;
      Check(CalculatePanelTotals(p,l) && MathAbs(p-expected_profit)<1e-8 && MathAbs(l-expected_loss)<1e-8,"other-instance close excluded from own totals");
      // Test CLOSEALLINDEXORDERS separately with the current instance.
      manual_trade.SetExpertMagicNumber(MagicNumber);
      Check(manual_trade.Buy(0.2,_Symbol,0,0,0,FamilyComment()),"open own all-index fixture");
      own_ticket=FindTicket(MagicNumber);
      if(PositionSelectByTicket(own_ticket)) own_id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      QueuePanelClose(0); test_partial=1; ProcessPanelClosures();
      Check(PositionSelectByTicket(own_ticket) && MathAbs(PositionGetDouble(POSITION_VOLUME)-0.1)<1e-8 &&
            PanelClosePending(own_id),"partially filled panel close stays queued");
      Check(OrderSelect(pending_ticket),"pending order remains after all-index button");
      stage++;
     }
   else if(stage==5)
     {
      ProcessPanelClosures();
      Check(!PositionSelectByTicket(own_ticket) && PositionSelectByTicket(foreign_ticket),"all-index retry completes own family only");
      double net=IndependentNet(own_id);
      expected_profit+=net>0?net:0; expected_loss+=net<0?-net:0;
      stage++;
     }
   else if(stage==6)
     {
      // History notifications and server-second boundaries must settle after a send.
      double p,l;
      Check(CalculatePanelTotals(p,l) && MathAbs(p-expected_profit)<1e-8 && MathAbs(l-expected_loss)<1e-8,"button close updates own totals");
      manual_trade.SetExpertMagicNumber(0); manual_trade.PositionClose(foreign_ticket);
      Check(OrderSelect(pending_ticket) && manual_trade.OrderDelete(pending_ticket),"pending fixture preserved until explicit cleanup");
      ObjectDelete(0,"user_line");
      UpdatePanel();
      ChartRedraw();
      ChartScreenShot(0,"Sessivex_v2_1_panel.png",1000,650);
      stage++;
     }
   else if(stage==7)
     {
      completed=true;
      PrintFormat("PANEL_TEST FINAL passed=%d test_failed=%d positions=%d",passed,test_failed,PositionsTotal());
      TesterStop();
     }
  }

void OnTimer() { }
void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request,const MqlTradeResult &result)
  { SessivexTransaction(trans,request,result); }
void OnDeinit(const int reason) { SessivexDeinit(reason); }
double OnTester() { return completed && test_failed==0?1:-1; }

