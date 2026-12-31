//+------------------------------------------------------------------+
//| TA-Helper-EA-V2.mq5 – handelt die Signale von TA-Helper-V3
//+------------------------------------------------------------------+
// NUR DEMO: Auf einem echten Konto handelt dieser EA nicht. Das ist fest eingebaut und keine Einstellung.
//
// Ablauf: Eine Kerze schließt mit einem Signal -> Einstieg zur Eröffnung der nächsten Kerze, Stop-Loss vom Indikator,
//   Take-Profit = RR x Risiko. Immer nur eine Position je Symbol und Magic. Kein Nachkaufen, kein Martingale.
// Der Indikator TA-Helper-V3 steckt schon in der EX5-Datei. Mit "Anzeige" erscheint er im Chart.
//   Seine Boxen sind die Rückrechnung ab Kerzeneröffnung. Echte Positionen können wegen Spread und Schutzregeln abweichen.
//
// Neu in V2: Methode wählbar wie im Indikator (Kaskade, BOS, Liquidation ...). Damit lassen sie sich im Strategietester vergleichen.
//   Die Methoden mit Liquidation brauchen für Bitcoin aktuelle Daten vom TA-Helper-OI-Dienst, sonst zählt das Tick-Volumen.
//
// Lizenz: Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/)
// Berechnung nach "Technical Analysis Consulting Table (TACT)" von despotak und SoftKill21
//+------------------------------------------------------------------+
#property copyright   "VrilyaSS – Berechnung nach TACT von despotak, SoftKill21"
#property link        "https://github.com/VrilyaSSLuxion/TA-Helper-MT5"
#property version     "2.00"
#property description "Handelt die Signale von TA Helper V3 mit Stop-Loss und Take-Profit"
#property description "Nur für Demo-Konten. Keine Anlageberatung. Lizenz: MPL 2.0"
#resource "\\Indicators\\TA-Helper-V3.ex5"
#include <Trade\Trade.mqh>

enum ENUM_TA_METHODE
  {
   ME_EIGEN = 0,        // Eigene Einstellung (siehe unten)
   ME_V1,               // V1: jeder Wechsel auf STRONG
   ME_V2,               // V2: höhere Zeitebene + Abstand
   ME_KASKADE,          // Kaskade: alle höheren Zeitebenen stimmen zu
   ME_REIHE,            // Kaskade in Reihe: von oben nach unten gedreht
   ME_BOS,              // BOS + höhere Zeitebene
   ME_TABOS,            // TA + frischer BOS + höhere Zeitebene
   ME_LIQGEGEN,         // Liquidation, dann Umkehr (Longs geholt: BUY)
   ME_LIQMIT            // Liquidation, dann mit Schwung (Shorts geholt: BUY)
  };
enum ENUM_TA_SIG
  {
   TS_STRONG = 0,       // STRONG BUY / STRONG SELL
   TS_ALLE,             // Auch BUY / SELL
   TS_BOS               // Strukturbruch (BOS)
  };
enum ENUM_TA_SL
  {
   TL_ATR = 0,          // ATR
   TL_SWING,            // Swing-Hoch/Tief
   TL_KERZE             // Hoch/Tief der Signalkerze
  };
enum ENUM_TA_FBOS
  {
   FB_AUS = 0,          // Aus
   FB_RICHTUNG,         // Letzter BOS in Signalrichtung
   FB_FRISCH            // Letzter BOS in Signalrichtung und frisch
  };
enum ENUM_TA_FLIQ
  {
   FL_AUS = 0,          // Aus
   FL_GEGEN,            // Umkehr: Longs geholt: BUY, Shorts geholt: SELL
   FL_MIT               // Mit Schwung: Shorts geholt: BUY, Longs geholt: SELL
  };
enum ENUM_TA_LQ
  {
   LQ_AUTO = 0,         // Bitcoin: Open Interest (falls Datei da), sonst Tick-Volumen
   LQ_VOL,              // Immer Tick-Volumen
   LQ_OI                // Immer Open Interest von Bitcoin
  };
enum ENUM_LOT
  {
   LOT_RISIKO = 0,      // Risiko in % vom Kapital
   LOT_FEST             // Feste Lotgröße
  };
enum ENUM_RICHTUNG
  {
   RI_BEIDE = 0,        // Long und Short
   RI_LONG,             // Nur Long
   RI_SHORT             // Nur Short
  };

input ENUM_TA_METHODE  InpMethode   = ME_V2;         // METHODE
input group "Handel (nur Demo-Konten)"
input ENUM_LOT         InpLotArt    = LOT_RISIKO;    // Positionsgröße
input double           InpRisiko    = 0.5;           // Risiko je Trade in % vom Kapital
input double           InpLots      = 0.01;          // Feste Lotgröße
input double           InpRR        = 2.0;           // Take-Profit in R
input double           InpBE        = 0.0;           // Stop auf Einstieg ab X R Gewinn (0 = aus)
input ENUM_RICHTUNG    InpRichtung  = RI_BEIDE;      // Richtung
input bool             InpGegen     = false;         // Bei Gegensignal schließen und drehen
input long             InpMagic     = 26123002;      // Magic (je Chart eine andere)
input group "Schutz"
input double           InpMaxSpread = 15.0;          // Spread höchstens in % vom Stop-Abstand (0 = aus)
input double           InpTagVerl   = 3.0;           // Tagesverlust in %, danach Pause bis morgen (0 = aus)
input int              InpVon       = 0;             // Einstiege ab Stunde (Serverzeit)
input int              InpBis       = 24;            // Einstiege bis Stunde (24 = ganzer Tag)
input int              InpSlippage  = 30;            // Abweichung beim Einstieg in Punkten
input group "Stop-Loss (gilt für alle Methoden)"
input ENUM_TA_SL       InpSlArt     = TL_ATR;        // Stop-Loss Art
input double           InpSlAtr     = 2.0;           // ATR: Abstand (x ATR 14)
input int              InpSlSwing   = 10;            // Swing: Anzahl Kerzen (mit Signalkerze)
input double           InpSlPuffer  = 0.2;           // Swing und Signalkerze: Puffer (x ATR 14)
input group "Methode Eigene Einstellung"
input ENUM_TA_SIG      InpSignal    = TS_STRONG;     // Signal kommt von
input int              InpF1        = 1;             // Höhere Zeitebenen, die zustimmen müssen (0 bis 3)
input bool             InpF1Reihe   = false;         // ... und von oben nach unten nacheinander gedreht haben
input double           InpF2        = 1.5;           // Höchstens x ATR von der EMA 20 weg (0 = aus)
input double           InpF3        = 0.0;           // ADX mindestens (0 = aus)
input ENUM_TA_FBOS     InpF4        = FB_AUS;        // Strukturbruch (BOS)
input ENUM_TA_FLIQ     InpF5        = FL_AUS;        // Liquidation zuerst
input group "Zeitebenen, BOS und Liquidation (alle Methoden)"
input string           InpKette     = "";            // Höhere Zeitebenen (leer = automatisch, sonst z. B. H1, H4, D1)
input int              InpBosN      = 5;             // BOS: Hoch/Tief gilt nach X Kerzen links und rechts
input int              InpBosFrisch = 10;            // BOS: frisch bis X Kerzen danach
input ENUM_TA_LQ       InpLqQuelle  = LQ_AUTO;       // Liquidation: neue Positionen aus
input int              InpLqFenster = 12;            // Liquidation: gilt X Kerzen lang
input double           InpLqGross   = 30.0;          // Liquidation: Level zählt ab X % des größten
input int              InpLqUtc     = 2;             // Serverzeit im Winter: Stunden vor UTC (Sommerzeit automatisch)
input group "Anzeige"
input bool             InpAnzeige   = true;          // Indikator im Chart zeigen
input bool             InpKnopf     = true;          // Knopf EIN/AUS und Statuszeile zeigen

CTrade   g_trade;
int      g_h = INVALID_HANDLE;
datetime g_bar = 0;            // Kerze, deren Eröffnung schon bearbeitet ist
bool     g_an = true;          // Knopf
bool     g_drin = false;       // Indikator in den Chart gelegt
string   g_status = "";
string   g_pre = "";
string   g_gv = "";

bool Demo()
  {
   return(MQLInfoInteger(MQL_TESTER) || AccountInfoInteger(ACCOUNT_TRADE_MODE) == ACCOUNT_TRADE_MODE_DEMO);
  }
bool Sichtbar() { return(!MQLInfoInteger(MQL_TESTER) || MQLInfoInteger(MQL_VISUAL_MODE)); }

//+------------------------------------------------------------------+
int OnInit()
  {
   if(InpRR <= 0 || InpSlAtr <= 0 || InpSlSwing < 1 || (InpLotArt == LOT_RISIKO ? InpRisiko <= 0 || InpRisiko > 10 : InpLots <= 0) || InpVon < 0 || InpBis > 24)
     {
      Print("TA Helper EA: Bitte RR, Stop, Uhrzeit und Positionsgröße prüfen (Risiko über 0 und höchstens 10 %).");
      return(INIT_PARAMETERS_INCORRECT);
     }
   const bool zeig = InpAnzeige && Sichtbar();
// MT5 zählt jede Überschrift (input group) des Indikators als eigenen Text-Parameter mit
   g_h = iCustom(_Symbol, _Period, "::Indicators\\TA-Helper-V3.ex5", !zeig, InpMethode, false,
                 "", InpSlArt, InpSlAtr, InpSlSwing, InpSlPuffer,
                 "", InpSignal, InpF1, InpF1Reihe, InpF2, InpF3, InpF4, InpF5,
                 "", InpKette, InpBosN, InpBosFrisch, InpLqQuelle, InpLqFenster, InpLqGross, InpLqUtc,
                 "", InpRR, MQLInfoInteger(MQL_TESTER) ? 2000 : 20000);
   if(g_h == INVALID_HANDLE)
     {
      Print("TA Helper EA: Der Indikator lässt sich nicht laden, Fehler ", GetLastError());
      return(INIT_FAILED);
     }
   if(zeig)
      g_drin = ChartIndicatorAdd(0, 0, g_h);
   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetDeviationInPoints(InpSlippage);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   g_bar = iTime(_Symbol, _Period, 0);                   // erst das nächste Signal handeln, kein altes nachholen
   g_pre = "TAHEA2_" + IntegerToString(InpMagic) + "_";
   g_gv  = "TAHEA2." + IntegerToString(ChartID()) + "." + IntegerToString(InpMagic);
   g_an  = MQLInfoInteger(MQL_TESTER) || !GlobalVariableCheck(g_gv) || GlobalVariableGet(g_gv) > 0;
   g_status = "wartet auf Signal";
   if(!Demo())
      Print("TA Helper EA: Echtes Konto erkannt. Dieser EA handelt nur auf Demo-Konten.");
   EventSetTimer(1);
   Anzeige();
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   ObjectsDeleteAll(0, g_pre);
   if(g_drin)
      ChartIndicatorDelete(0, 0, "TA Helper V3");
   if(g_h != INVALID_HANDLE)
      IndicatorRelease(g_h);
   if(reason == REASON_REMOVE)
      GlobalVariableDel(g_gv);
  }

//+------------------------------------------------------------------+
//| Position dieses EA suchen. fremd: andere Position auf dem Symbol |
//+------------------------------------------------------------------+
ulong Meine(bool &fremd)
  {
   fremd = false;
   ulong t = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      const ulong x = PositionGetTicket(i);
      if(x == 0 || PositionGetString(POSITION_SYMBOL) != _Symbol)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) == InpMagic) t = x;
      else                                               fremd = true;
     }
   return(t);
  }

double TagErgebnis()                                      // geschlossene Trades von heute plus offene Position
  {
   const datetime jetzt = TimeCurrent();
   double z = 0;
   if(HistorySelect(jetzt - jetzt % 86400, jetzt + 60))
      for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
        {
         const ulong d = HistoryDealGetTicket(i);
         if(HistoryDealGetInteger(d, DEAL_MAGIC) == InpMagic && HistoryDealGetString(d, DEAL_SYMBOL) == _Symbol)
            z += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) + HistoryDealGetDouble(d, DEAL_COMMISSION);
        }
   bool fremd;
   const ulong t = Meine(fremd);
   if(t > 0 && PositionSelectByTicket(t))
      z += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
   return(z);
  }

double Lots(const ENUM_ORDER_TYPE typ, const double e, const double sl)
  {
   const double mi = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), ma = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), st = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double l = InpLots;
   if(InpLotArt == LOT_RISIKO)
     {
      double v = 0;
      if(!OrderCalcProfit(typ, _Symbol, 1.0, e, sl, v) || v >= 0)
         return(0);
      l = MathMin(AccountInfoDouble(ACCOUNT_EQUITY), AccountInfoDouble(ACCOUNT_BALANCE)) * InpRisiko / 100 / -v;
     }
   if(st > 0)
      l = MathFloor(l / st + 1e-7) * st;                  // abrunden, damit das Risiko nie größer wird
   l = NormalizeDouble(MathMin(l, ma), 8);
   return(l < mi - 1e-9 ? 0 : l);
  }

void Melde(const string s)
  {
   if(s != g_status)
      Print("TA Helper EA: ", s);
   g_status = s;
  }

//+------------------------------------------------------------------+
//| Signal der letzten Kerze handeln. false = gleich noch einmal     |
//+------------------------------------------------------------------+
bool Signal()
  {
   if(BarsCalculated(g_h) < Bars(_Symbol, _Period))
      return(false);
   double a[1], b[1], s[1], h[1];
   if(CopyBuffer(g_h, 0, 1, 1, a) != 1 || CopyBuffer(g_h, 1, 1, 1, b) != 1 || CopyBuffer(g_h, 5, 1, 1, s) != 1)
      return(false);
   if((CopyBuffer(g_h, 10, 1, 1, h) != 1 || h[0] == EMPTY_VALUE))
      return(false);                                      // höhere Zeitebene wird noch geladen
   const int dir = (a[0] == 1) ? 1 : (b[0] == 1) ? -1 : 0;
   if(dir == 0)
      return(true);
   const string na = (dir > 0) ? "BUY" : "SELL";
   if((InpRichtung == RI_LONG && dir < 0) || (InpRichtung == RI_SHORT && dir > 0))
      return(true);
   bool fremd;
   const ulong t = Meine(fremd);
   if(t > 0)
     {
      if(!InpGegen || !PositionSelectByTicket(t) || (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) == (dir > 0))
         return(true);
      if(!g_trade.PositionClose(t))
        {
         Melde("Schließen bei Gegensignal fehlgeschlagen: " + g_trade.ResultRetcodeDescription());
         return(true);
        }
     }
   if(fremd && AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING)
     { Melde(na + " ausgelassen: andere Position auf diesem Symbol (Netting-Konto)"); return(true); }
   MqlDateTime d;
   TimeToStruct(TimeCurrent(), d);
   const bool zeit = (InpVon <= InpBis) ? (d.hour >= InpVon && d.hour < InpBis) : (d.hour >= InpVon || d.hour < InpBis);
   if(!zeit)
     { Melde(na + " ausgelassen: außerhalb der Handelszeit"); return(true); }
   if(InpTagVerl > 0 && TagErgebnis() <= -AccountInfoDouble(ACCOUNT_BALANCE) * InpTagVerl / 100)
     { Melde(na + " ausgelassen: Tagesverlust erreicht"); return(true); }

   MqlTick q;
   if(!SymbolInfoTick(_Symbol, q) || q.ask <= 0 || q.bid <= 0)
      return(false);
   const double ts = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE), g = (ts > 0) ? ts : _Point;
   const double e = (dir > 0) ? q.ask : q.bid, sl = NormalizeDouble(MathRound(s[0] / g) * g, _Digits), risk = (e - sl) * dir;
   const double tp = NormalizeDouble(MathRound((e + dir * InpRR * risk) / g) * g, _Digits);
   const double least = MathMax((double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point, _Point);
// Der Stop löst bei Long am Bid aus, bei Short am Ask
   if(((dir > 0) ? q.bid - sl : sl - q.ask) < least || MathAbs(tp - e) < least)
     { Melde(na + " ausgelassen: Stop zu nah am Kurs"); return(true); }
   if(InpMaxSpread > 0 && (q.ask - q.bid) > risk * InpMaxSpread / 100)
     { Melde(StringFormat("%s ausgelassen: Spread ist %.0f %% vom Stop-Abstand", na, 100 * (q.ask - q.bid) / risk)); return(true); }
   const ENUM_ORDER_TYPE typ = (dir > 0) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   const double l = Lots(typ, e, sl);
   if(l <= 0)
     { Melde(na + " ausgelassen: Schon die kleinste Lotgröße wäre mehr Risiko als eingestellt"); return(true); }
   double m = 0;
   if(!OrderCalcMargin(typ, _Symbol, l, e, m) || m > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
     { Melde(na + " ausgelassen: zu wenig freie Margin"); return(true); }
   const bool ok = g_trade.PositionOpen(_Symbol, typ, l, e, sl, tp, "TA Helper EA");
   const uint rc = g_trade.ResultRetcode();
   if(ok && (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED || rc == TRADE_RETCODE_DONE_PARTIAL))
      Melde(StringFormat("%s %.2f Lot, SL %s, TP %s", na, l, DoubleToString(sl, _Digits), DoubleToString(tp, _Digits)));
   else
     {
      Melde(na + " abgelehnt: " + g_trade.ResultRetcodeDescription());
      if(rc == TRADE_RETCODE_REQUOTE || rc == TRADE_RETCODE_PRICE_CHANGED || rc == TRADE_RETCODE_PRICE_OFF)
         return(false);
     }
   return(true);
  }

void Absichern()                                          // Stop auf Einstieg
  {
   if(InpBE <= 0)
      return;
   bool fremd;
   const ulong t = Meine(fremd);
   if(t == 0 || !PositionSelectByTicket(t))
      return;
   const int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
   const double e = NormalizeDouble(PositionGetDouble(POSITION_PRICE_OPEN), _Digits), sl = PositionGetDouble(POSITION_SL), tp = PositionGetDouble(POSITION_TP), c = PositionGetDouble(POSITION_PRICE_CURRENT);
   if(sl <= 0 || tp <= 0 || (sl - e) * dir >= -_Point / 2)
      return;
   const double r = MathAbs(tp - e) / InpRR;
   const double least = SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL) * _Point;
   if((c - e) * dir >= InpBE * r && (c - e) * dir > least)
      g_trade.PositionModify(t, e, tp);
  }

void OnTick()
  {
   if(!Demo())
      return;
   Absichern();
   const datetime t = iTime(_Symbol, _Period, 0);
   if(t == g_bar || t == 0)
      return;
   if(!g_an || !TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED))
     {
      g_bar = t;                                          // Signale in der Pause verfallen
      return;
     }
// Klappt es nicht sofort (Requote, Indikator noch nicht fertig), höchstens 30 Sekunden lang weiter versuchen
   if(Signal() || TimeCurrent() - t > 30)
      g_bar = t;
  }

//+------------------------------------------------------------------+
//| Knopf und Statuszeile                                            |
//+------------------------------------------------------------------+
void Anzeige()
  {
   if(!InpKnopf || !Sichtbar())
      return;
   const string k = g_pre + "Knopf", s = g_pre + "Status";
   if(ObjectFind(0, k) < 0)
     {
      ObjectCreate(0, k, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, k, OBJPROP_CORNER, CORNER_RIGHT_UPPER);
      ObjectSetInteger(0, k, OBJPROP_XDISTANCE, 98);
      ObjectSetInteger(0, k, OBJPROP_YDISTANCE, 24);
      ObjectSetInteger(0, k, OBJPROP_XSIZE, 90);
      ObjectSetInteger(0, k, OBJPROP_YSIZE, 24);
      ObjectSetInteger(0, k, OBJPROP_FONTSIZE, 9);
      ObjectSetInteger(0, k, OBJPROP_COLOR, clrWhite);
      ObjectSetInteger(0, k, OBJPROP_HIDDEN, true);
      ObjectCreate(0, s, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, s, OBJPROP_CORNER, CORNER_RIGHT_UPPER);
      ObjectSetInteger(0, s, OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER);
      ObjectSetInteger(0, s, OBJPROP_XDISTANCE, 106);
      ObjectSetInteger(0, s, OBJPROP_YDISTANCE, 28);
      ObjectSetInteger(0, s, OBJPROP_FONTSIZE, 9);
      ObjectSetInteger(0, s, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, s, OBJPROP_SELECTABLE, false);
     }
   const color bg = (color)ChartGetInteger(0, CHART_COLOR_BACKGROUND);
   const bool frei = TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) && MQLInfoInteger(MQL_TRADE_ALLOWED);
   bool fremd;
   string z = g_status;
   const ulong t = Meine(fremd);
   if(t > 0 && PositionSelectByTicket(t))
      z = StringFormat("%s %.2f Lot, %+.2f %s", PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? "BUY" : "SELL", PositionGetDouble(POSITION_VOLUME), PositionGetDouble(POSITION_PROFIT), AccountInfoString(ACCOUNT_CURRENCY));
   if(!g_an)    z = "Pause, keine neuen Trades";
   if(!frei)    z = "Algo-Handel ist in MT5 ausgeschaltet";
   if(!Demo())  z = "Echtes Konto: Dieser EA handelt nur auf Demo-Konten";
   const bool an = g_an && frei && Demo();
   ObjectSetString(0, k, OBJPROP_TEXT, g_an ? "EA: EIN" : "EA: AUS");
   ObjectSetInteger(0, k, OBJPROP_BGCOLOR, an ? C'19,130,60' : C'150,45,45');
   ObjectSetInteger(0, k, OBJPROP_STATE, false);
   ObjectSetString(0, s, OBJPROP_TEXT, z);
   ObjectSetInteger(0, s, OBJPROP_COLOR, (bg & 255) + ((bg >> 8) & 255) + ((bg >> 16) & 255) > 384 ? C'40,40,40' : clrWhite);
  }
void OnTimer()
  {
   Anzeige();
   ChartRedraw();
  }
void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id != CHARTEVENT_OBJECT_CLICK || sparam != g_pre + "Knopf")
      return;
   g_an = !g_an;
   GlobalVariableSet(g_gv, g_an ? 1 : 0);
   Anzeige();
   ChartRedraw();
  }
//+------------------------------------------------------------------+
