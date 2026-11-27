// Approved Compact design. Controls never cancel pending orders.
#ifndef SESSIVEX_PANEL_21
#define SESSIVEX_PANEL_21
#include "Sessivex_Book_v2_1.mqh"

string panel_prefix="SX21_PANEL_";
string panel_status="Ready";
CTrade panel_trade;
bool panel_objects_ok=true;
int panel_width=510;

string CloseButtonName(int group) { return panel_prefix+"close_"+IntegerToString(group); }

string CloseButtonText(int group)
  {
   string labels[]={"CLOSEALLINDEXORDERS","CLOSEALLUS30","CLOSEALLUS100","CLOSEALLUS500","CLOSEALLUS2000"};
   return labels[group];
  }

void PanelObject(string key,ENUM_OBJECT type,int x,int y,int width=0,int height=0)
  {
   if(!ObjectCreate(0,key,type,0,0,0)) panel_objects_ok=false;
   ObjectSetInteger(0,key,OBJPROP_CORNER,CORNER_LEFT_UPPER);
   ObjectSetInteger(0,key,OBJPROP_XDISTANCE,x);
   ObjectSetInteger(0,key,OBJPROP_YDISTANCE,y);
   ObjectSetInteger(0,key,OBJPROP_XSIZE,width);
   ObjectSetInteger(0,key,OBJPROP_YSIZE,height);
   ObjectSetInteger(0,key,OBJPROP_SELECTABLE,false);
   ObjectSetInteger(0,key,OBJPROP_HIDDEN,true);
   ObjectSetInteger(0,key,OBJPROP_BACK,false);
   ObjectSetInteger(0,key,OBJPROP_ZORDER,type==OBJ_BUTTON?2:1);
  }

void PanelLabel(string name,string text,int x,int y,int size,color ink,string font="Arial")
  {
   string key=panel_prefix+name;
   PanelObject(key,OBJ_LABEL,x,y);
   ObjectSetInteger(0,key,OBJPROP_ANCHOR,ANCHOR_LEFT_UPPER);
   ObjectSetInteger(0,key,OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,key,OBJPROP_COLOR,ink);
   ObjectSetString(0,key,OBJPROP_FONT,font);
   ObjectSetString(0,key,OBJPROP_TEXT,text);
  }

void PanelRule(string name,int y)
  {
   string key=panel_prefix+name;
   PanelObject(key,OBJ_RECTANGLE_LABEL,36,y,panel_width-36,1);
   ObjectSetInteger(0,key,OBJPROP_BGCOLOR,C'54,62,73');
   ObjectSetInteger(0,key,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   ObjectSetInteger(0,key,OBJPROP_COLOR,C'54,62,73');
  }

void PanelButton(int group,int x,int y,int width)
  {
   string key=CloseButtonName(group);
   PanelObject(key,OBJ_BUTTON,x,y,width,34);
   ObjectSetInteger(0,key,OBJPROP_BGCOLOR,group==0?C'204,51,65':C'167,45,57');
   ObjectSetInteger(0,key,OBJPROP_BORDER_COLOR,C'180,60,70');
   ObjectSetInteger(0,key,OBJPROP_COLOR,clrWhite);
   ObjectSetInteger(0,key,OBJPROP_FONTSIZE,panel_width<430?8:9);
   ObjectSetString(0,key,OBJPROP_FONT,"Arial");
   ObjectSetString(0,key,OBJPROP_TEXT,CloseButtonText(group));
  }

bool CreatePanel()
  {
   if(!panel_enabled) return true;
   ObjectsDeleteAll(0,panel_prefix);
   panel_objects_ok=true;
   long chart_width=ChartGetInteger(0,CHART_WIDTH_IN_PIXELS);
   panel_width=(int)MathMax(320,MathMin(510,chart_width-36));
   string key=panel_prefix+"background";
   PanelObject(key,OBJ_RECTANGLE_LABEL,18,38,panel_width,472);
   ObjectSetInteger(0,key,OBJPROP_BGCOLOR,C'21,24,28');
   ObjectSetInteger(0,key,OBJPROP_COLOR,C'54,62,73');
   ObjectSetInteger(0,key,OBJPROP_BORDER_TYPE,BORDER_FLAT);
   int right=36+(panel_width-28)/2;
   PanelLabel("title","SESSIVEX EA",36,55,11,clrWhite);
   PanelLabel("version","2.1",panel_width-12,57,9,clrSilver);
   PanelRule("top-rule",86);
   PanelLabel("clock-label","NEW YORK TIME",36,109,9,clrSilver);
   PanelLabel("clock","--:--:--",panel_width-173,99,20,clrWhite,"Consolas");
   PanelLabel("zone","EST",panel_width-20,112,9,clrSilver);
   PanelRule("clock-rule",141);
   PanelLabel("profit-label","TOTAL PROFIT",36,158,9,clrSilver);
   PanelLabel("loss-label","TOTAL LOSS",right,158,9,clrSilver);
   PanelLabel("profit","--",36,182,16,C'76,221,138',"Consolas");
   PanelLabel("loss","--",right,182,16,C'255,114,122',"Consolas");
   PanelRule("totals-rule",220);
   PanelLabel("since-label","ATTACHED SINCE",36,237,9,clrSilver);
   PanelLabel("since","--",36,256,10,clrWhite);
   PanelLabel("server-label","Broker server time",36,277,9,clrSilver);
   PanelLabel("scope",_Symbol+" | Magic "+(string)MagicNumber,36,302,9,clrSilver);
   PanelLabel("scope-detail","Closed positions | This instance",36,321,9,clrSilver);
   int col=(panel_width-44)/2;
   PanelButton(1,36,350,col); PanelButton(2,44+col,350,col);
   PanelButton(3,36,391,col); PanelButton(4,44+col,391,col);
   PanelButton(0,36,432,panel_width-36);
   PanelLabel("close-scope","Close scope: all Sessivex instances",36,476,9,clrSilver);
   PanelLabel("status","Ready",36,493,8,clrSilver);
   return panel_objects_ok;
  }

void CleanTradeMarks()
  {
   // Only known EA arrows are removed; the user's unrelated drawings are preserved.
   for(int i=ObjectsTotal(0)-1;i>=0;i--)
     {
      string name=ObjectName(0,i);
      if(StringFind(name,"REV20_")==0 && ObjectGetInteger(0,name,OBJPROP_TYPE)==OBJ_ARROW)
         ObjectDelete(0,name);
     }
   ChartSetInteger(0,CHART_SHOW_TRADE_HISTORY,false);
   ChartSetInteger(0,CHART_SHOW_TRADE_LEVELS,false);
  }

void UpdatePanel()
  {
   if(!panel_enabled) return;
   datetime utc=TimeGMT();
   bool clock_ok=true;
   if(MQLInfoInteger(MQL_TESTER))
      clock_ok=ServerUTC(TimeCurrent(),BrokerDSTRule,BrokerUTCOffsetWinter,BrokerUTCOffsetSummer,utc);
   bool summer=USDST(utc);
   ObjectSetString(0,panel_prefix+"clock",OBJPROP_TEXT,clock_ok?TimeToString(utc-(summer?4:5)*3600,TIME_SECONDS):"--:--:--");
   ObjectSetString(0,panel_prefix+"zone",OBJPROP_TEXT,summer?"EDT":"EST");
   datetime now=TimeCurrent();
   if(statistics_dirty || statistics_checked==0 || now-statistics_checked>=5)
     {
      double profit,loss;
      statistics_valid=CalculatePanelTotals(profit,loss);
      if(statistics_valid) { total_profit=profit; total_loss=loss; statistics_dirty=false; }
      statistics_checked=now;
     }
   string currency=AccountInfoString(ACCOUNT_CURRENCY);
   int digits=(int)AccountInfoInteger(ACCOUNT_CURRENCY_DIGITS);
   string p=statistics_valid?"+"+DoubleToString(total_profit,digits)+" "+currency:"--";
   string l=statistics_valid?DoubleToString(total_loss,digits)+" "+currency:"--";
   ObjectSetString(0,panel_prefix+"profit",OBJPROP_TEXT,p);
   ObjectSetString(0,panel_prefix+"loss",OBJPROP_TEXT,l);
   int max_chars=MathMax(StringLen(p),StringLen(l));
   int size=(int)MathMax(8,MathMin(16,(panel_width-44)/2.0/MathMax(1,max_chars)/0.85));
   ObjectSetInteger(0,panel_prefix+"profit",OBJPROP_FONTSIZE,size);
   ObjectSetInteger(0,panel_prefix+"loss",OBJPROP_FONTSIZE,size);
   ObjectSetString(0,panel_prefix+"since",OBJPROP_TEXT,TimeToString(statistics_start,TIME_DATE|TIME_SECONDS));
   ObjectSetString(0,panel_prefix+"status",OBJPROP_TEXT,statistics_valid?panel_status:"History unavailable - totals pending");
   ChartRedraw(0);
  }

bool HasPositionOrder(ulong id)
  {
   for(int i=OrdersTotal()-1;i>=0;i--)
      if(OrderGetTicket(i)!=0 && (ulong)OrderGetInteger(ORDER_POSITION_ID)==id) return true;
   return false;
  }

// Snapshot the currently open matching positions. Never queues future entries.
void QueuePanelClose(int group)
  {
   if(tester_mode) return;
   int queued=0,failed=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0) continue;
      string selected_symbol=PositionGetString(POSITION_SYMBOL);
      int detected=DetectIndexGroup(selected_symbol);
      if(detected==0 || (group!=0 && detected!=group)) continue;
      ulong id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      bool owned; ulong magic; string symbol; double net,remaining; datetime closed_at;
      if(!ReadPositionBook(id,owned,magic,symbol,net,remaining,closed_at)) { failed++; continue; }
      if(!owned) continue;
      string path=PositionFile(id,".close");
      if(FileIsExist(path,BookLocation())) { queued++; continue; }
      int f=FileOpen(path,FILE_READ|FILE_WRITE|FILE_BIN|BookLocation());
      if(f==INVALID_HANDLE) { failed++; continue; }
      bool ok=true;
      if(FileSize(f)==0) { ok=(FileWriteLong(f,0)==8); FileFlush(f); }
      FileClose(f);
      if(ok) queued++; else failed++;
     }
   panel_status=StringFormat("Queued: %d | Unavailable: %d",queued,failed);
   PrintFormat("PANEL_CLOSE group=%d queued=%d unavailable=%d",group,queued,failed);
  }

// The persistent request survives reconnect/restart and includes partial-fill retries.
// An exclusive per-position file serializes requests from different chart instances.
void ProcessPanelClosures()
  {
   if(tester_mode) return;
   int pending=0,closed=0,failed=0;
   for(int i=PositionsTotal()-1;i>=0;i--)
     {
      ulong ticket=PositionGetTicket(i);
      if(ticket==0) continue;
      ulong id=(ulong)PositionGetInteger(POSITION_IDENTIFIER);
      string path=PositionFile(id,".close");
      if(!FileIsExist(path,BookLocation())) continue;
      pending++;
      if(!TradingAllowed()) { panel_status="Close pending - trading unavailable"; continue; }
      int f=FileOpen(path,FILE_READ|FILE_WRITE|FILE_BIN|BookLocation());
      if(f==INVALID_HANDLE) continue;
      datetime last=FileSize(f)==8?(datetime)FileReadLong(f):0;
      datetime now=TimeTradeServer();
      if(now<=0 || (last>0 && now>=last && now-last<CloseRetrySeconds)) { FileClose(f); continue; }
      bool owned; ulong magic; string symbol; double net,remaining; datetime closed_at;
      if(!ReadPositionBook(id,owned,magic,symbol,net,remaining,closed_at)) { FileClose(f); failed++; continue; }
      if(!owned)
        {
         FileClose(f); FileDelete(path,BookLocation());
         panel_status="Close refused - mixed/foreign position";
         PrintFormat("PANEL_CLOSE refused position=%I64u mixed/foreign ownership",id);
         continue;
        }
      if(HasPositionOrder(id)) { FileClose(f); continue; }
      if(!PositionSelectByTicket(ticket)) { FileClose(f); continue; }
      if(!panel_trade.SetTypeFillingBySymbol(symbol)) { FileClose(f); failed++; continue; }
      FileSeek(f,0,SEEK_SET);
      if(FileWriteLong(f,(long)now)!=8) { FileClose(f); failed++; continue; }
      FileFlush(f);
      panel_trade.SetExpertMagicNumber(magic);
      panel_trade.SetAsyncMode(false);
      bool sent=panel_trade.PositionClose(ticket,(ulong)DeviationPoints);
      uint rc=panel_trade.ResultRetcode();
      PrintFormat("PANEL_CLOSE_RESULT ticket=%I64u sent=%d retcode=%u %s",ticket,(int)sent,rc,panel_trade.ResultRetcodeDescription());
      bool gone=!PositionSelectByTicket(ticket);
      FileClose(f);
      if(gone) { FileDelete(path,BookLocation()); closed++; pending--; }
      else if(!sent || (rc!=TRADE_RETCODE_DONE && rc!=TRADE_RETCODE_DONE_PARTIAL && rc!=TRADE_RETCODE_PLACED)) failed++;
      statistics_dirty=true;
     }
   if(closed>0 || failed>0) panel_status=StringFormat("Closed: %d | Pending: %d | Failed: %d",closed,pending,failed);
  }

bool PanelClosePending(ulong id) { if(tester_mode) return false; return FileIsExist(PositionFile(id,".close"),BookLocation()); }

void OnChartEvent(const int id,const long &lparam,const double &dparam,const string &sparam)
  {
   if(!panel_enabled) return;
   if(id==CHARTEVENT_CHART_CHANGE) { CreatePanel(); UpdatePanel(); return; }
   if(id!=CHARTEVENT_OBJECT_CLICK) return;
   for(int group=0;group<=4;group++)
      if(sparam==CloseButtonName(group))
        {
         ObjectSetInteger(0,sparam,OBJPROP_STATE,false);
         QueuePanelClose(group); ProcessPanelClosures(); UpdatePanel();
         return;
        }
  }
#endif
