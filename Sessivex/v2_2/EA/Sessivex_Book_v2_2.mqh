// Sessivex 2.2: family ownership and complete-position accounting.
#ifndef SESSIVEX_BOOK_22
#define SESSIVEX_BOOK_22

const string FamilyTag="SXEA:";
datetime statistics_start=0;
bool statistics_dirty=true,statistics_valid=false;
double total_profit=0,total_loss=0;
datetime statistics_checked=0;
string book_test_run="";

int BookLocation() { return MQLInfoInteger(MQL_TESTER)?0:FILE_COMMON; }

string BookFolder()
  {
   ulong hash=0xcbf29ce484222325;
   string server=AccountInfoString(ACCOUNT_SERVER);
   for(int i=0;i<StringLen(server);i++) hash=(hash^(ulong)StringGetCharacter(server,i))*0x100000001b3;
   string folder=StringFormat("Sessivex\\%I64d_%I64u\\",AccountInfoInteger(ACCOUNT_LOGIN),hash);
   if(MQLInfoInteger(MQL_TESTER))
     {
      if(book_test_run=="") book_test_run=StringFormat("test_%I64u\\",GetTickCount64());
      folder+=book_test_run;
     }
   return folder;
  }

string FamilyComment() { return FamilyTag+StringSubstr(TradeComment,0,26); }

string PositionFile(ulong id,string suffix)
  { return BookFolder()+StringFormat("position_%I64u",id)+suffix; }

bool TaggedOpening(ulong deal)
  {
   long type=HistoryDealGetInteger(deal,DEAL_TYPE);
   return (type==DEAL_TYPE_BUY || type==DEAL_TYPE_SELL) &&
          HistoryDealGetInteger(deal,DEAL_ENTRY)==DEAL_ENTRY_IN &&
          HistoryDealGetInteger(deal,DEAL_REASON)==DEAL_REASON_EXPERT &&
          StringFind(HistoryDealGetString(deal,DEAL_COMMENT),FamilyTag)==0;
  }

// The registry stores the opening deal, not the position's changeable current comment.
bool RegisteredOpening(ulong id,ulong deal)
  {
   int f=FileOpen(PositionFile(id,".owner"),FILE_READ|FILE_BIN|FILE_SHARE_READ|BookLocation());
   if(f==INVALID_HANDLE) return false;
   bool ok=(FileSize(f)==8 && (ulong)FileReadLong(f)==deal);
   FileClose(f);
   return ok;
  }

bool RegisterOpening(ulong id,ulong deal)
  {
   if(RegisteredOpening(id,deal)) return true;
   int f=FileOpen(PositionFile(id,".owner"),FILE_WRITE|FILE_BIN|BookLocation());
   if(f==INVALID_HANDLE) return false;
   bool ok=(FileWriteLong(f,(long)deal)==8);
   FileFlush(f); FileClose(f);
   return ok;
  }

bool InitializeStatistics()
  {
   datetime now=TimeTradeServer();
   if(now<=0) return false;
   int f=FileOpen(BookFolder()+state_key+".since",FILE_READ|FILE_WRITE|FILE_BIN|BookLocation());
   if(f==INVALID_HANDLE) return false;
   bool ok=true;
   if(FileSize(f)==0)
     {
      statistics_start=now;
      ok=(FileWriteLong(f,(long)now)==8);
      FileFlush(f);
     }
   else if(FileSize(f)==8)
     {
      statistics_start=(datetime)FileReadLong(f);
      ok=(statistics_start>0 && statistics_start<=now);
     }
   else ok=false;
   FileClose(f);
   return ok;
  }

// All cash flows attached to this position are included, including manual exits.
// A foreign addition/reversal invalidates ownership; manual reductions do not.
bool ReadPositionBook(ulong id,bool &owned,ulong &magic,string &symbol,
                      double &net,double &remaining,datetime &closed_at)
  {
   owned=false; magic=0; symbol=""; net=0; remaining=0; closed_at=0;
   if(!HistorySelectByPosition(id)) return false;
   ulong first=0,opening_order=0; long first_time=0;
   bool first_tagged=false;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0) return false;
      long type=HistoryDealGetInteger(d,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL) continue;
      if(HistoryDealGetInteger(d,DEAL_ENTRY)!=DEAL_ENTRY_IN) continue;
      long t=HistoryDealGetInteger(d,DEAL_TIME_MSC);
      if(first==0 || t<first_time || (t==first_time && d<first))
        {
         first=d; first_time=t;
         // Capture identity while this opening deal is selected by GetTicket.
         magic=(ulong)HistoryDealGetInteger(d,DEAL_MAGIC);
         symbol=HistoryDealGetString(d,DEAL_SYMBOL);
         opening_order=(ulong)HistoryDealGetInteger(d,DEAL_ORDER);
         first_tagged=TaggedOpening(d);
        }
     }
   if(first==0) return true;
   if(!first_tagged && !RegisteredOpening(id,first)) return true;
   // Recover a missed transaction or a restart using the fixed opening-deal tag.
   if(!RegisterOpening(id,first)) return false;
   owned=true;
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0) return false;
      net+=HistoryDealGetDouble(d,DEAL_PROFIT)+HistoryDealGetDouble(d,DEAL_COMMISSION)+
           HistoryDealGetDouble(d,DEAL_SWAP)+HistoryDealGetDouble(d,DEAL_FEE);
      long type=HistoryDealGetInteger(d,DEAL_TYPE);
      if(type!=DEAL_TYPE_BUY && type!=DEAL_TYPE_SELL) continue;
      long entry=HistoryDealGetInteger(d,DEAL_ENTRY);
      if(entry==DEAL_ENTRY_IN)
        {
         // Multiple fills of the original order are valid. A later addition is not.
         if((ulong)HistoryDealGetInteger(d,DEAL_MAGIC)!=magic ||
            (ulong)HistoryDealGetInteger(d,DEAL_ORDER)!=opening_order) owned=false;
         remaining+=HistoryDealGetDouble(d,DEAL_VOLUME);
        }
      else if(entry==DEAL_ENTRY_OUT || entry==DEAL_ENTRY_OUT_BY)
        {
         remaining-=HistoryDealGetDouble(d,DEAL_VOLUME);
         datetime t=(datetime)HistoryDealGetInteger(d,DEAL_TIME);
         if(t>closed_at) closed_at=t;
        }
      else owned=false; // INOUT reversal: mixed exposure must not be closed as Sessivex.
     }
   return true;
  }

bool PositionStillOpen(ulong id)
  {
   for(int i=PositionsTotal()-1;i>=0;i--)
      if(PositionGetTicket(i)!=0 && (ulong)PositionGetInteger(POSITION_IDENTIFIER)==id) return true;
   return false;
  }

void ClassifyClosedResult(double net,double &profit,double &loss)
  {
   if(net>0) profit+=net;
   else if(net<0) loss-=net;
  }

bool CalculatePanelTotals(double &profit,double &loss)
  {
   profit=0; loss=0;
   if(statistics_start<=0 || !HistorySelect(statistics_start,TimeCurrent())) return false;
   ulong ids[];
   for(int i=0;i<HistoryDealsTotal();i++)
     {
      ulong d=HistoryDealGetTicket(i);
      if(d==0) return false;
      if(HistoryDealGetString(d,DEAL_SYMBOL)!=_Symbol) continue;
      long entry=HistoryDealGetInteger(d,DEAL_ENTRY);
      if(entry!=DEAL_ENTRY_OUT && entry!=DEAL_ENTRY_OUT_BY) continue;
      ulong id=(ulong)HistoryDealGetInteger(d,DEAL_POSITION_ID);
      int n=ArraySize(ids);
      if(id>0) { ArrayResize(ids,n+1); ids[n]=id; }
     }
   ArraySort(ids);
   for(int i=0;i<ArraySize(ids);i++)
     {
      if(i>0 && ids[i]==ids[i-1]) continue;
      bool owned; ulong magic; string symbol; double net,remaining; datetime closed_at;
      if(!ReadPositionBook(ids[i],owned,magic,symbol,net,remaining,closed_at)) return false;
      if(!owned || SlotForMagic(magic)<0 || symbol!=_Symbol || closed_at<statistics_start ||
         MathAbs(remaining)>1e-8 || PositionStillOpen(ids[i])) continue;
      ClassifyClosedResult(net,profit,loss);
     }
   return true;
  }

string NormalizeIndexName(string name)
  {
   StringToUpper(name);
   string result="";
   for(int i=0;i<StringLen(name);i++)
     {
      ushort c=StringGetCharacter(name,i);
      if((c>=65 && c<=90) || (c>=48 && c<=57)) result+=StringSubstr(name,i,1);
     }
   return result;
  }

bool HasIndexAlias(string name,string aliases)
  {
   string parts[];
   int count=StringSplit(aliases,',',parts);
   for(int i=0;i<count;i++)
     {
      int offset=StringFind(name,parts[i]);
      while(offset>=0)
        {
         int end=offset+StringLen(parts[i]);
         ushort after=(end<StringLen(name)?StringGetCharacter(name,end):0);
         if(after<48 || after>57) return true;
         offset=StringFind(name,parts[i],offset+1);
        }
     }
   return false;
  }

int IndexGroupFromName(string symbol)
  {
   string name=NormalizeIndexName(symbol);
   string aliases[]={"US30,WS30,DJ30,DJI30,DJI,DOW30,DOWJONES,WALLSTREET30",
                     "US100,UT100,USTEC,USTECH100,NAS100,NASDAQ100,NASDAQ,NDX100,NDX",
                     "US500,SP500,SPX500,SPX,SPINDEX500",
                     "US2000,US2K,RUS2000,RUSSELL2000,RUSSELL,RTY2000,RTY,USSMALLCAP2000,USSMALL2000"};
   int group=0;
   for(int i=0;i<4;i++)
      if(HasIndexAlias(name,aliases[i])) { if(group!=0) return -1; group=i+1; }
   return group;
  }

int DetectIndexGroup(string symbol)
  {
   int group=IndexGroupFromName(symbol);
   if(group!=0) return group>0?group:0;
   group=IndexGroupFromName(SymbolInfoString(symbol,SYMBOL_DESCRIPTION));
   return group>0?group:0;
  }
#endif
