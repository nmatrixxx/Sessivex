$ErrorActionPreference = 'Stop'
$source = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '../EA/Sessivex_EA_v2_0.mq5')
$function = [regex]::Match($source, '(?s)double BalanceLots\([^}]+\}').Value
if (!$function) { throw 'Production BalanceLots function not found' }
$function = $function.Replace('double BalanceLots(', 'public static double BalanceLots(')
$adapter = @'
using System;
public static class VolumeTests {
static bool MathIsValidNumber(double x) { return !double.IsNaN(x) && !double.IsInfinity(x); }
static double MathFloor(double x) { return Math.Floor(x); }
static double NormalizeDouble(double x,int n) { return Math.Round(x,n); }
'@
$harness = @'
static int count;
static void Check(double balance,double rate,double step,double expected) {
  count++; double actual=BalanceLots(balance,rate,step);
  if(Math.Abs(actual-expected)>1e-8) throw new Exception("balance="+balance+" step="+step+" expected="+expected+" actual="+actual);
}
public static int Run() {
  Check(1000,1,0.01,1); Check(2000,1,0.01,2); Check(500,1,0.01,0.5);
  Check(1234,1,0.01,1.23); Check(999,1,0.1,0.9); Check(1000,1,0.25,1);
  Check(1234,1,0.25,1); Check(5,1,0.01,0); Check(1000,0.1,0.01,0.1);
  Check(0,1,0.01,0); Check(-100,1,0.01,0); Check(1000,1,0,0);
  Check(double.NaN,1,0.01,0); Check(double.PositiveInfinity,1,0.01,0);
  Check(1000,0,0.01,0); Check(1000,double.NaN,0.01,0);
  for(int cents=1;cents<=200000;cents++) {
    double balance=cents/100.0;
    double expected=(double)(decimal.Floor((decimal)cents/1000)/100);
    Check(balance,1,0.01,expected);
  }
  return count;
}
}
'@
Add-Type -TypeDefinition ($adapter + $function + $harness)
"PASS: $([VolumeTests]::Run()) volume assertions, production function through C# syntax adapter."
"Scope: balance scaling and downward step rounding; not an MT5 order-execution test."
