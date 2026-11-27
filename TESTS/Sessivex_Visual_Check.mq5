// Tester-only wrapper: production trading code plus chart-object and fill audits.
#define OnInit SessivexInit
#define OnTradeTransaction SessivexTransaction
#include "../EA/Sessivex_EA_v2_0.mq5"
#undef OnInit
#undef OnTradeTransaction

long audit_entry_msc=0;

int OnInit()
  {
   if(!MQLInfoInteger(MQL_TESTER)) { Print("Validation wrapper is tester-only"); return INIT_FAILED; }
   int result=SessivexInit();
   if(result!=INIT_SUCCEEDED) return result;
   PrintFormat("VALIDATION_CHART bars=%d autoscroll=%d shift=%d grid=%d",
               (int)ChartGetInteger(0,CHART_MODE),(int)ChartGetInteger(0,CHART_AUTOSCROLL),
               (int)ChartGetInteger(0,CHART_SHIFT),(int)ChartGetInteger(0,CHART_SHOW_GRID));
   return result;
  }

void OnTradeTransaction(const MqlTradeTransaction &trans,const MqlTradeRequest &request,const MqlTradeResult &result)
  {
   SessivexTransaction(trans,request,result);
   if(trans.type!=TRADE_TRANSACTION_DEAL_ADD || trans.symbol!=_Symbol || !HistoryDealSelect(trans.deal)) return;
   if((ulong)HistoryDealGetInteger(trans.deal,DEAL_MAGIC)!=MagicNumber) return;
   long msc=HistoryDealGetInteger(trans.deal,DEAL_TIME_MSC);
   long entry=HistoryDealGetInteger(trans.deal,DEAL_ENTRY);
   string marker=StringFormat("REV20_%I64u_%I64u",MagicNumber,trans.deal);
   long side=HistoryDealGetInteger(trans.deal,DEAL_TYPE);
   long expected_color=(entry==DEAL_ENTRY_IN?(side==DEAL_TYPE_BUY?clrLime:clrRed):clrGold);
   long expected_arrow=(entry==DEAL_ENTRY_IN?(side==DEAL_TYPE_BUY?233:234):251);
   PrintFormat("VALIDATION_MARKER deal=%I64u exists=%d time_ok=%d price_ok=%d color_ok=%d arrow_ok=%d",trans.deal,
               (int)(ObjectFind(0,marker)>=0),
               (int)(ObjectGetInteger(0,marker,OBJPROP_TIME)==msc/1000),
               (int)(MathAbs(ObjectGetDouble(0,marker,OBJPROP_PRICE)-HistoryDealGetDouble(trans.deal,DEAL_PRICE))<_Point/2),
               (int)(ObjectGetInteger(0,marker,OBJPROP_COLOR)==expected_color),
               (int)(ObjectGetInteger(0,marker,OBJPROP_ARROWCODE)==expected_arrow));
   if(entry==DEAL_ENTRY_IN)
     {
      audit_entry_msc=msc;
      datetime day=Midnight((datetime)(msc/1000));
      datetime target=(ReferenceMode==BROKER_SESSION_OPEN?day:day+16*3600+30*60);
      MqlRates bars[];
      if(CopyRates(_Symbol,PERIOD_M1,target,(datetime)(msc/1000),bars)>0)
        {
         ObjectCreate(0,"VALIDATION_REFERENCE",OBJ_HLINE,0,0,bars[0].open);
         ObjectSetInteger(0,"VALIDATION_REFERENCE",OBJPROP_COLOR,clrAqua);
         ObjectSetDouble(0,"VALIDATION_REFERENCE",OBJPROP_PRICE,bars[0].open);
         PrintFormat("VALIDATION_REFERENCE independent_time=%s price=%.*f",TimeToString(bars[0].time,TIME_DATE|TIME_SECONDS),_Digits,bars[0].open);
        }
     }
   else if(entry==DEAL_ENTRY_OUT && audit_entry_msc>0)
     {
      PrintFormat("VALIDATION_HOLD elapsed_msc=%I64d required_msc=%I64d pass=%d",msc-audit_entry_msc,
                  (long)HoldSeconds*1000,(int)(msc-audit_entry_msc>=(long)HoldSeconds*1000));
     }
  }
