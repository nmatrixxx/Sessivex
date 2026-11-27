#ifndef SESSIVEX_CLOCK_MQH
#define SESSIVEX_CLOCK_MQH
enum ENUM_BROKER_DST { BROKER_DST_FIXED=0, BROKER_DST_US=1, BROKER_DST_EU=2 };

datetime ClockDate(int year,int month,int day,int hour=0,int minute=0)
  {
   MqlDateTime x={};
   x.year=year; x.mon=month; x.day=day; x.hour=hour; x.min=minute;
   return StructToTime(x);
  }

int Sunday(int year,int month,int occurrence)
  {
   MqlDateTime x; TimeToStruct(ClockDate(year,month,1),x);
   return 1+(7-x.day_of_week)%7+(occurrence-1)*7;
  }

int LastSunday(int year,int month)
  {
   datetime next=(month==12?ClockDate(year+1,1,1):ClockDate(year,month+1,1));
   MqlDateTime x; TimeToStruct(next-86400,x);
   return x.day-x.day_of_week;
  }

// Modern US rules only (2007 onward): 07:00 UTC start, 06:00 UTC end.
bool USDST(datetime utc)
  {
   MqlDateTime x; TimeToStruct(utc,x);
   return utc>=ClockDate(x.year,3,Sunday(x.year,3,2),7) &&
          utc<ClockDate(x.year,11,Sunday(x.year,11,1),6);
  }

int BrokerOffset(datetime utc,ENUM_BROKER_DST rule,int winter,int summer)
  {
   if(rule==BROKER_DST_FIXED) return winter;
   bool dst=USDST(utc);
   if(rule==BROKER_DST_EU)
     {
      MqlDateTime x; TimeToStruct(utc,x);
      dst=utc>=ClockDate(x.year,3,LastSunday(x.year,3),1) &&
          utc<ClockDate(x.year,10,LastSunday(x.year,10),1);
     }
   return dst?summer:winter;
  }

// Reject duplicated/nonexistent wall-clock timestamps at DST transitions.
bool ServerUTC(datetime server,ENUM_BROKER_DST rule,int winter,int summer,datetime &utc)
  {
   datetime a=server-winter*3600;
   datetime b=server-summer*3600;
   bool valid_a=(a+BrokerOffset(a,rule,winter,summer)*3600==server);
   bool valid_b=(b+BrokerOffset(b,rule,winter,summer)*3600==server);
   if(valid_a && valid_b && a!=b) return false;
   if(!valid_a && !valid_b) return false;
   utc=valid_a?a:b;
   return true;
  }

// Bounds avoid a premature exit when history falls inside a repeated DST hour.
bool ServerUTCBounds(datetime server,ENUM_BROKER_DST rule,int winter,int summer,datetime &earliest,datetime &latest)
  {
   datetime a=server-winter*3600;
   datetime b=server-summer*3600;
   bool va=(a+BrokerOffset(a,rule,winter,summer)*3600==server);
   bool vb=(b+BrokerOffset(b,rule,winter,summer)*3600==server);
   if(!va && !vb) return false;
   earliest=va?a:b; latest=earliest;
   if(vb) { if(b<earliest) earliest=b; if(b>latest) latest=b; }
   return true;
  }

bool NYOpenServer(datetime scheduled,ENUM_BROKER_DST rule,int winter,int summer,datetime &server_open)
  {
   datetime utc;
   if(!ServerUTC(scheduled,rule,winter,summer,utc)) return false;
   datetime ny=utc+(USDST(utc)?-4:-5)*3600;
   MqlDateTime x; TimeToStruct(ny,x);
   if(x.year<2007) return false;
   datetime local_open=ClockDate(x.year,x.mon,x.day,9,30);
   // At 09:30 the US DST transition, if any, is already complete.
   datetime utc_open=local_open+(USDST(local_open+5*3600)?4:5)*3600;
   server_open=utc_open+BrokerOffset(utc_open,rule,winter,summer)*3600;
   MqlDateTime server_day; TimeToStruct(scheduled,server_day);
   MqlDateTime ref_day; TimeToStruct(server_open,ref_day);
   return server_day.year==ref_day.year && server_day.mon==ref_day.mon && server_day.day==ref_day.day;
  }
#endif
