$ErrorActionPreference = 'Stop'
$source = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '../EA/Sessivex_Clock.mqh')
# Execute the production arithmetic through a small MQL-to-C# syntax adapter.
# Only date primitives and reference/struct syntax are adapted; rules stay in the MQH.
$source = $source -replace '(?m)^#.*$', ''
$source = $source -replace '\bdatetime\b', 'long'
$source = $source -replace 'long &(\w+)', 'ref long $1'
$source = $source -replace 'MqlDateTime x=\{\};', 'MqlDateTime x=new MqlDateTime();'
$source = [regex]::Replace($source, 'TimeToStruct\(([^;]+),([a-zA-Z_]+)\)', 'TimeToStruct($1,out $2)')
$source = $source -replace 'ServerUTC\(scheduled,rule,winter,summer,utc\)', 'ServerUTC(scheduled,rule,winter,summer,ref utc)'
$source = $source -replace 'long utc;', 'long utc=0;'
$source = $source -replace '(?m)^(long|int|bool) (\w+)\(', 'public static $1 $2('
$source = $source -replace 'enum ENUM_BROKER_DST', 'public enum ENUM_BROKER_DST'
$source = $source -replace '\bBROKER_DST_FIXED\b', 'ENUM_BROKER_DST.BROKER_DST_FIXED'
$source = $source -replace '\bBROKER_DST_US\b', 'ENUM_BROKER_DST.BROKER_DST_US'
$source = $source -replace '\bBROKER_DST_EU\b', 'ENUM_BROKER_DST.BROKER_DST_EU'
$source = $source -replace 'public enum ENUM_BROKER_DST \{ ENUM_BROKER_DST.BROKER_DST_FIXED=0, ENUM_BROKER_DST.BROKER_DST_US=1, ENUM_BROKER_DST.BROKER_DST_EU=2 \}', 'public enum ENUM_BROKER_DST { BROKER_DST_FIXED=0, BROKER_DST_US=1, BROKER_DST_EU=2 }'
$adapter = @'
using System;
public static class ClockTests {
public struct MqlDateTime { public int year,mon,day,hour,min,sec,day_of_week; }
static readonly DateTime epoch=new DateTime(1970,1,1,0,0,0,DateTimeKind.Utc);
static long StructToTime(MqlDateTime x) { return (long)(new DateTime(x.year,x.mon,x.day,x.hour,x.min,x.sec,DateTimeKind.Utc)-epoch).TotalSeconds; }
static void TimeToStruct(long t,out MqlDateTime x) { DateTime d=epoch.AddSeconds(t); x=new MqlDateTime {year=d.Year,mon=d.Month,day=d.Day,hour=d.Hour,min=d.Minute,sec=d.Second,day_of_week=(int)d.DayOfWeek}; }
'@
$harness = @'
static int count;
static void Check(bool ok,string label) { count++; if(!ok) throw new Exception(label); }
public static int Run() {
  var ny=TimeZoneInfo.FindSystemTimeZoneById("Eastern Standard Time");
  var eu=TimeZoneInfo.FindSystemTimeZoneById("GTB Standard Time");
  for(int y=2007;y<=2035;y++) for(DateTime d=new DateTime(y,1,1);d.Year==y;d=d.AddDays(1)) {
    DateTime nyOpen=d.AddHours(9).AddMinutes(30);
    DateTime utc=TimeZoneInfo.ConvertTimeToUtc(nyOpen,ny);
    long u=(long)(utc-epoch).TotalSeconds;
    Check(USDST(u)==ny.IsDaylightSavingTime(nyOpen),"US DST "+d);
    foreach(ENUM_BROKER_DST rule in Enum.GetValues(typeof(ENUM_BROKER_DST))) {
      int offset=rule==ENUM_BROKER_DST.BROKER_DST_FIXED?2:rule==ENUM_BROKER_DST.BROKER_DST_US?(ny.IsDaylightSavingTime(nyOpen)?3:2):(int)eu.GetUtcOffset(utc).TotalHours;
      long expected=u+offset*3600;
      long schedule=(long)(utc.AddHours(offset).Date.AddHours(23)-epoch).TotalSeconds;
      long actual=0;
      Check(NYOpenServer(schedule,rule,2,3,ref actual) && actual==expected,"NY reference "+d+" "+rule);
    }
  }
  long answer=0;
  Check(!NYOpenServer(ClockDate(2006,6,1,23),ENUM_BROKER_DST.BROKER_DST_US,2,3,ref answer),"pre-2007 rejected");
  Check(!NYOpenServer(ClockDate(2026,3,30,1),ENUM_BROKER_DST.BROKER_DST_US,2,3,ref answer),"different server session rejected");
  Check(ServerUTC(ClockDate(2026,2,1,23),ENUM_BROKER_DST.BROKER_DST_US,2,3,ref answer) && answer==ClockDate(2026,2,1,21),"winter inverse");
  Check(!ServerUTC(ClockDate(2026,3,8,9),ENUM_BROKER_DST.BROKER_DST_US,2,3,ref answer),"nonexistent spring hour rejected");
  Check(!ServerUTC(ClockDate(2026,11,1,8),ENUM_BROKER_DST.BROKER_DST_US,2,3,ref answer),"repeated autumn hour rejected");
  long lo=0,hi=0;
  Check(ServerUTCBounds(ClockDate(2026,11,1,8),ENUM_BROKER_DST.BROKER_DST_US,2,3,ref lo,ref hi) && hi-lo==3600,"ambiguous interval bounded");
  Check(BrokerOffset(ClockDate(2026,3,8,6,59),ENUM_BROKER_DST.BROKER_DST_US,2,3)==2,"US before transition");
  Check(BrokerOffset(ClockDate(2026,3,8,7),ENUM_BROKER_DST.BROKER_DST_US,2,3)==3,"US transition");
  Check(BrokerOffset(ClockDate(2026,3,29,1),ENUM_BROKER_DST.BROKER_DST_EU,2,3)==3,"EU transition");
  return count;
}
}
'@
Add-Type -TypeDefinition ($adapter + $source + $harness)
$passed = [ClockTests]::Run()
"PASS: $passed clock assertions against Windows timezone data (2007-2035)."
"Scope: production MQH arithmetic through syntax adapter; not an MT5 runtime or order-execution test."
