//+------------------------------------------------------------------+
//| TA-Helper-V3.mq5 – TA helper / TACT für MetaTrader 5
//+------------------------------------------------------------------+
// Nachbau des TradingView-Indikators "Technical Analysis Consulting Table (TACT)" / "TA helper" (Pine Script v4)
// von despotak und SoftKill21. 11 Oszillatoren, 17 Durchschnitte und 4 Pivot-Arten stimmen ab:
// STRONG SELL, SELL, NEUTRAL, BUY oder STRONG BUY. Diese Abstimmung rechnet wie in V1 und V2.
//
// NEU IN V3
//   Methoden: Ganz oben in den Eingaben wählbar, oder per Klick in der Tabelle "Methoden-Vergleich".
//     V1               jeder Wechsel auf STRONG
//     V2               dazu höhere Zeitebene und Abstand zur EMA 20
//     Kaskade          bis zu drei höhere Zeitebenen zeigen in dieselbe Richtung (z. B. Tag, 4h, 1h für einen 15-Minuten-Chart)
//     Kaskade in Reihe dazu müssen sie von oben nach unten nacheinander gedreht haben
//     BOS + höhere TF  Signal ist der Strukturbruch: Schluss über dem letzten Hoch (unter dem letzten Tief)
//     TA + BOS         STRONG-Signal höchstens 10 Kerzen nach einem Strukturbruch, höhere Zeitebene stimmt zu
//     Liquidation      STRONG-Signal erst, nachdem ein geschätztes Liquidations-Level geholt wurde
//     Eigene           alles einzeln einstellbar
//   Boxen: Schilder mittig auf den Linien wie im VuManChu Cipher B, bis zu 10 TP-Linien, Klick auf ein altes Signal öffnet seine Box.
//   Tabellen: RR-Stufen bis 12, längste Gewinn- und Verlustserie, Auge zum Ausblenden des ganzen Indikators.
//
// LIQUIDATIONS-LEVEL SIND GESCHÄTZT (Rechenweg wie "VrilyaSS Liquidation Levels"): Neue Positionen werden mit Hebel 5x bis 100x
//   angenommen, ihre Liquidationspreise gesammelt. Erreicht der Kurs einen großen Haufen, gilt er als geholt.
//   Für Bitcoin kommen die neuen Positionen aus dem Open Interest (Datei TAH-OI-BTC.csv, siehe TA-Helper-OI-Dienst),
//   sonst aus dem Tick-Volumen. Das Tick-Volumen ist nur ein grober Ersatz.
//
// SIGNALE stehen bei Kerzenschluss fest und verschwinden nicht mehr. Einstieg ist die Eröffnung der nächsten Kerze.
//   Boxen, Tabellen und Alarme kennen nur einen Trade gleichzeitig. Trifft eine Kerze Stop und Ziel, zählt das als Verlust.
//   Von höheren Zeitebenen zählen nur fertige Kerzen.
//
// BUFFER FÜR EAs (iCustom + CopyBuffer, ab Kerze 1 lesen):
//   0 Long-Signal  1 Short-Signal (1 oder 0, alle Signale der gewählten Methode)  2 Zustand (-2 STRONG SELL ... 2 STRONG BUY)
//   3 Stimmen Buy  4 Stimmen Sell  5 Stop-Loss-Preis zum Signal  6 ATR 14
//   7 Pivots (Buy-Sell)  8 Oszillatoren (Buy-Sell)  9 Durchschnitte (Buy-Sell)
//  10 Zustand der nächsthöheren Zeitebene (EMPTY_VALUE = Verlauf fehlt noch)  11 STRONG-Signal ohne Filter (1, -1 oder 0)
//  12 Richtung des letzten Strukturbruchs  13 Liquidation im Zeitfenster (1 Longs, 2 Shorts, 3 beide, 0 keine)
//
// Lizenz: Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/)
// © SoftKill21, © despotak (Original) – MT5-Fassung: VrilyaSS, Dezember 2026
//+------------------------------------------------------------------+
#property copyright   "Original (TradingView): TACT von despotak, SoftKill21 – MT5-Fassung: VrilyaSS"
#property link        "https://github.com/VrilyaSSLuxion/TA-Helper-MT5"
#property version     "3.00"
#property description "TA Helper V3 – 32 Prüfungen stimmen ab, acht Methoden im Vergleich"
#property description "Mit Positions-Boxen, Backtest-Tabelle und Kerzen-Countdown"
#property description "Keine Anlageberatung. Lizenz: MPL 2.0"
#property indicator_chart_window
#property indicator_buffers 14
#property indicator_plots   14
#define ANZ_BUF 14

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
enum ENUM_TA_BOX
  {
   BOX_HAKEN = 0,       // Nur aktuelles Signal, alte mit Haken oder X
   BOX_AKTUELL,         // Nur aktuelles Signal
   BOX_KURZ,            // Alle Signale, alte Boxen schmal
   BOX_STRICHE,         // Striche statt Boxen
   BOX_LABELS,          // Keine Boxen, nur BUY / SELL
   BOX_ALLE             // Alle Boxen in voller Länge
  };
enum ENUM_TA_TEXT
  {
   BTX_SCHILD = 0,      // Schilder mittig auf den Linien (wie VuManChu)
   BTX_RECHTS,          // Schilder rechts neben der Box
   BTX_TEXT,            // Nur Schrift, mittig auf den Linien
   BTX_INNEN,           // Nur Schrift, innerhalb der Box (wie V2)
   BTX_AUS              // Aus
  };
enum ENUM_TA_POS
  {
   POS_OL = 0,          // oben links
   POS_OM,              // oben Mitte
   POS_OR,              // oben rechts
   POS_UL,              // unten links
   POS_UM,              // unten Mitte
   POS_UR               // unten rechts
  };

input bool             InpOnlyCalc  = false;         // Nur rechnen, nichts zeichnen (für EAs)
input ENUM_TA_METHODE  InpMethode   = ME_V2;         // METHODE
input bool             InpKlick     = true;          // Methode per Klick in der Vergleichstabelle wechseln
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
input group "Auswertung"
input double           InpRR        = 2.0;           // Take-Profit der Boxen in R
input int              InpBars      = 20000;         // So viele Kerzen auswerten
input string           InpRRListe   = "1, 1.5, 2, 3, 4, 5, 6, 7, 8, 9, 10"; // Backtest-Tabelle: RR-Stufen (Komma, max. 12)
input int              InpSerie     = 100;           // Längste Serien aus den letzten X Trades (0 = alle)
input double           InpGebuehr   = 0.0;           // Gebühr je Trade in % vom Preis (Spread zählt immer mit)
input group "TA-Tabelle"
input bool             InpTaShow    = true;          // TA-Tabelle anzeigen
input string           InpTaSym     = "";            // Symbol (leer = Chart)
input ENUM_TIMEFRAMES  InpTaTF      = PERIOD_CURRENT;// Zeitebene (aktuell = Chart)
input string           InpTaListe   = "M5, M15, H1, H4, D1"; // Weitere Zeitebenen (Komma, leer = aus)
input ENUM_TA_POS      InpTaPos     = POS_UL;        // Position
input int              InpTaFont    = 8;             // Schriftgröße
input group "Backtest-Tabelle und Methoden-Vergleich"
input bool             InpBtShow    = true;          // Backtest-Tabelle anzeigen
input ENUM_TA_POS      InpBtPos     = POS_OL;        // Position
input bool             InpMvShow    = true;          // Methoden-Vergleich anzeigen
input ENUM_TA_POS      InpMvPos     = POS_OL;        // Position (gleiche Ecke: darunter)
input int              InpBtFont    = 8;             // Schriftgröße
input group "Positions-Boxen"
input bool             InpBoxShow   = true;          // Positions-Boxen und BUY/SELL anzeigen
input ENUM_TA_BOX      InpBoxArt    = BOX_HAKEN;     // Darstellung
input ENUM_TA_TEXT     InpBoxText   = BTX_SCHILD;    // Entry, SL und TP beschriften
input bool             InpBoxPreis  = true;          // Preise dazuschreiben
input bool             InpTpLinien  = true;          // TP-Linien anzeigen (TP1, TP2, TP3 ...)
input string           InpTpListe   = "1, 2, 3";     // TP-Linien in R (Komma, max. 10)
input int              InpBoxAkt    = 5;             // Aktuelle Box: X Kerzen nach rechts verlängern
input int              InpBoxBreit  = 3;             // Alte Boxen und Striche: X Kerzen breit
input int              InpBoxMax    = 100;           // Anzahl gezeichneter Signale (die letzten)
input color            InpColTP     = C'8,153,129';  // Farbe Gewinn-Bereich
input color            InpColSL     = C'242,54,69';  // Farbe Verlust-Bereich
input int              InpTransp    = 75;            // Transparenz der Boxen (0-100 %)
input group "Liquidations-Level im Chart"
input bool             InpLqZeig    = true;          // Level zeigen, wenn die Methode sie nutzt
input bool             InpLqImmer   = false;         // Level immer zeigen
input int              InpLqAnzahl  = 5;             // Level je Seite
input color            InpLqOben    = C'255,183,77'; // Farbe über dem Kurs (Shorts)
input color            InpLqUnten   = C'155,123,255';// Farbe unter dem Kurs (Longs)
input group "Kerzen-Countdown"
input bool             InpCdShow    = true;          // Countdown anzeigen
input string           InpCdListe   = "M1, M5, M15, H1"; // Weitere Zeitebenen (Komma, leer = nur Chart)
input int              InpCdFont    = 8;             // Schriftgröße
input int              InpCdX       = 30;            // Abstand rechts neben der Kerze (Pixel)
input bool             InpCdShift   = true;          // Rechten Chartrand einschalten (Platz für den Countdown)
input int              InpCdRot     = 10;            // Rot ab X Sekunden vor Kerzenschluss (0 = aus)
input int              InpCdOrange  = 5;             // Orange in den letzten X Sekunden (0 = aus)
input int              InpCdGruen   = 5;             // Grün in den ersten X Sekunden (0 = aus)
input group "Alarme (bei Kerzenschluss)"
input bool             InpAlPopup   = false;         // Fenster in MT5
input bool             InpAlPush    = false;         // Push aufs Handy
input bool             InpAlMail    = false;         // E-Mail
input bool             InpAlTon     = false;         // Ton

#define VORLAUF 300            // so viele Kerzen braucht die EMA 200 mindestens

double NaN = 0.0;              // wie "na" in Pine: jeder Vergleich damit ist falsch
double Div(const double a, const double b) { return(b == 0.0 ? NaN : a / b); }

//+------------------------------------------------------------------+
//| Die Abstimmung: rechnet die 32 Prüfungen für eine Kursreihe      |
//+------------------------------------------------------------------+
class CTa
  {
public:
   string            sym;
   ENUM_TIMEFRAMES   tf;
   int               n;
   MqlRates          r[];
   double            up[], dn[], rsi[], stR[], atr[], dp[], dm[], pl[], mi[], dx[], adx[];
   double            e5[], e10[], e12[], e20[], e26[], e30[], e50[], e100[], e200[], sg[], hi[], bb[], bp[], tr[], hx[];
   int               zs[], zb[], op[], oo[], om[], st[];   // Stimmen Sell/Buy, je Gruppe Buy-Sell, Zustand
   long              seit[];                             // Kerzenschluss, seit dem die Richtung gilt
   int               aS, aB, bS, bB, cS, cB;               // Stimmen der zuletzt gerechneten Kerze

   void              Init(const string s, const ENUM_TIMEFRAMES t) { sym = s; tf = t; n = 0; }
   void              Size(const int m);
   void              Calc(const int k);
   bool              Load(const int anzahl, const datetime ab);
   int               Fertig(const datetime bis);           // letzte Kerze, die bis dahin geschlossen war
private:
   double            Rma(const double &a[], const double &x[], const int k, const int len, const int ab);
   double            Ema(const double &a[], const int k, const int len);
   double            EmaSg(const double x, const int k);
   void              Pivot(const int k, const int art, double &R[], double &S[]);
   void              Vote(const bool s, const bool b, int &vs, int &vb) { if(s) vs++; if(b) vb++; }
   bool              Cross(const double a, const double b, const double a1, const double b1) { return((a > b && a1 <= b1) || (a < b && a1 >= b1)); }
  };

void CTa::Size(const int m)
  {
   const int res = 1000;
   ArrayResize(up, m, res); ArrayResize(dn, m, res); ArrayResize(rsi, m, res); ArrayResize(stR, m, res); ArrayResize(atr, m, res);
   ArrayResize(dp, m, res); ArrayResize(dm, m, res); ArrayResize(pl, m, res); ArrayResize(mi, m, res); ArrayResize(dx, m, res); ArrayResize(adx, m, res);
   ArrayResize(e5, m, res); ArrayResize(e10, m, res); ArrayResize(e12, m, res); ArrayResize(e20, m, res); ArrayResize(e26, m, res);
   ArrayResize(e30, m, res); ArrayResize(e50, m, res); ArrayResize(e100, m, res); ArrayResize(e200, m, res); ArrayResize(sg, m, res);
   ArrayResize(hi, m, res); ArrayResize(bb, m, res); ArrayResize(bp, m, res); ArrayResize(tr, m, res); ArrayResize(hx, m, res);
   ArrayResize(zs, m, res); ArrayResize(zb, m, res); ArrayResize(op, m, res); ArrayResize(oo, m, res); ArrayResize(om, m, res); ArrayResize(st, m, res); ArrayResize(seit, m, res);
  }

// Wilder-Glättung wie rma() in Pine, Startwert ist der einfache Durchschnitt. ab = erste gültige Kerze von x
double CTa::Rma(const double &a[], const double &x[], const int k, const int len, const int ab)
  {
   const int s = ab + len - 1;
   if(k < s)
      return(NaN);
   if(k > s)
      return((a[k - 1] * (len - 1) + x[k]) / len);
   double z = 0;
   for(int j = ab; j <= s; j++)
      z += x[j];
   return(z / len);
  }

double CTa::Ema(const double &a[], const int k, const int len)
  {
   if(k < len - 1)
      return(NaN);
   if(k > len - 1)
      return(a[k - 1] + (r[k].close - a[k - 1]) * 2.0 / (len + 1));
   double z = 0;
   for(int j = 0; j < len; j++)
      z += r[j].close;
   return(z / len);
  }

double CTa::EmaSg(const double x, const int k)
  {
   const int s = 25 + 8;
   if(k < s)
      return(NaN);
   if(k > s)
      return(sg[k - 1] + (x - sg[k - 1]) * 0.2);
   double z = 0;
   for(int j = 25; j <= s; j++)
      z += e12[j] - e26[j];
   return(z / 9);
  }

// Pivots aus der Kerze vor k. art: 0 Traditional, 1 Fibonacci, 2 Woodie, 3 Camarilla
void CTa::Pivot(const int k, const int art, double &R[], double &S[])
  {
   const double h = r[k - 1].high, l = r[k - 1].low, c = r[k - 1].close, d = h - l;
   const double p = (art == 2) ? (h + l + 2 * r[k - 1].open) / 4 : (h + l + c) / 3;
   if(art == 0 || art == 2)
     {
      R[0] = p + (p - l);  R[1] = p + d;  R[2] = h + 2 * (p - l);
      S[0] = p - (h - p);  S[1] = p - d;  S[2] = l - 2 * (h - p);
      return;
     }
   const double f1 = (art == 1) ? 0.382 : 1.1 / 12, f2 = (art == 1) ? 0.618 : 1.1 / 6, f3 = (art == 1) ? 1.0 : 1.1 / 4, m = (art == 1) ? p : c;
   R[0] = m + d * f1;  R[1] = m + d * f2;  R[2] = m + d * f3;
   S[0] = m - d * f1;  S[1] = m - d * f2;  S[2] = m - d * f3;
  }

void CTa::Calc(const int k)
  {
   aS = aB = bS = bB = cS = cB = 0;
   const double o = r[k].open, h = r[k].high, l = r[k].low, c = r[k].close;
   const double c1 = (k > 0) ? r[k - 1].close : c;
//--- Zwischenwerte
   const double d = c - c1;
   up[k] = MathMax(d, 0);
   dn[k] = MathMax(-d, 0);
   tr[k] = (k > 0) ? MathMax(h, c1) - MathMin(l, c1) : h - l;
   bp[k] = c - MathMin(l, c1);
   stR[k] = NaN;
//--- hi und bb halten die Glättung von up und dn für den RSI
   hi[k] = Rma(hi, up, k, 14, 1);
   hx[k] = Rma(hx, dn, k, 14, 1);
   rsi[k] = (k < 14) ? NaN : hx[k] == 0 ? 100 : hi[k] == 0 ? 0 : 100 - 100 / (1 + hi[k] / hx[k]);
   atr[k] = Rma(atr, tr, k, 14, 1);
   const double du = (k > 0) ? h - r[k - 1].high : 0, dd = (k > 0) ? r[k - 1].low - l : 0;
   dp[k] = (du > dd && du > 0) ? du : 0;
   dm[k] = (dd > du && dd > 0) ? dd : 0;
   pl[k] = Rma(pl, dp, k, 14, 1);
   mi[k] = Rma(mi, dm, k, 14, 1);
   const double p = (k >= 14) ? 100 * Div(pl[k], atr[k]) : NaN, q = (k >= 14) ? 100 * Div(mi[k], atr[k]) : NaN;
   dx[k] = (k < 14) ? 0 : (p + q == 0) ? 0 : 100 * MathAbs(p - q) / (p + q);
   if(!MathIsValidNumber(dx[k]))
      dx[k] = 0;
   adx[k] = Rma(adx, dx, k, 14, 14);
   e5[k] = Ema(e5, k, 5);     e10[k] = Ema(e10, k, 10);   e12[k] = Ema(e12, k, 12);   e20[k] = Ema(e20, k, 20);  e26[k] = Ema(e26, k, 26);
   e30[k] = Ema(e30, k, 30);  e50[k] = Ema(e50, k, 50);   e100[k] = Ema(e100, k, 100); e200[k] = Ema(e200, k, 200);
   const double mc = e12[k] - e26[k];
   sg[k] = EmaSg(mc, k);
//--- Bull Bear Power (wie im Original)
   const double hl = h - l;
   const double r1 = (c1 < o) ? MathMax(h - c1, hl) : hl;
   const double r2 = (c1 > o) ? MathMax(c1 - o, hl) : hl;
   double bull, bear;
   if(c == o)
     {
      if(h - c == c - l)
        {
         bull = (c1 > o) ? MathMax(hl, c - l) : r1;
         bear = (c1 < o) ? MathMax(o - l, h - c) : r2;
        }
      else
         if(h - c > c - l)
           {
            bull = (c1 < o) ? MathMax(h - c1, c - l) : h - o;
            bear = r2;
           }
         else
           {
            bull = r1;
            bear = (c1 > o) ? MathMax(c1 - l, h - c) : o - l;
           }
     }
   else
      if(c < o)
        {
         bull = (c1 < o) ? MathMax(h - c1, c - l) : MathMax(hl, c - l);
         bear = r2;
        }
      else
        {
         bull = r1;
         bear = (c1 > o) ? MathMax(c1 - l, h - c) : MathMax(o - l, h - c);
        }
   bb[k] = bull - bear;
   zs[k] = zb[k] = op[k] = oo[k] = om[k] = st[k] = 0;
   seit[k] = (long)r[k].time + PeriodSeconds(tf);
   if(k >= 28)
     {
      double x1 = rsi[k], x2 = rsi[k];
      for(int j = k - 13; j < k; j++) { x1 = MathMax(x1, rsi[j]); x2 = MathMin(x2, rsi[j]); }
      stR[k] = 100 * Div(rsi[k] - x2, x1 - x2);
     }
   if(k < 205)
      return;

//=== A. Oszillatoren
   Vote(rsi[k] < 30, rsi[k] > 70, aS, aB);
   double s3 = 0;                                        // Stochastik %K (14, 3)
   for(int m = k - 2; m <= k; m++)
     {
      double hh = r[m].high, ll = r[m].low;
      for(int j = m - 13; j < m; j++) { hh = MathMax(hh, r[j].high); ll = MathMin(ll, r[j].low); }
      s3 += Div(r[m].close - ll, hh - ll) * 100;
     }
   s3 /= 3;
   Vote(s3 < 20, s3 > 80, aS, aB);
//--- alle einfachen Durchschnitte in einem Durchgang
   double z = 0, s5 = 0, s10 = 0, s20 = 0, s30 = 0, s50 = 0, s100 = 0, vz = 0, vv = 0;
   for(int j = 0; j < 200; j++)
     {
      const double cj = r[k - j].close;
      z += cj;
      if(j < 20) { vz += cj * (double)r[k - j].tick_volume; vv += (double)r[k - j].tick_volume; }
      if(j == 4)  s5 = z / 5;
      if(j == 9)  s10 = z / 10;
      if(j == 19) s20 = z / 20;
      if(j == 29) s30 = z / 30;
      if(j == 49) s50 = z / 50;
      if(j == 99) s100 = z / 100;
     }
   const double s200 = z / 200;
   double md = 0;
   for(int j = 0; j < 20; j++)
      md += MathAbs(r[k - j].close - s20);
   const double cci = Div(c - s20, 0.015 * md / 20);
   Vote(cci < -100, cci > 100, aS, aB);
   Vote(q > p && adx[k] > 25, p > q && adx[k] > 25, aS, aB);
   double a5 = 0, a34 = 0;
   for(int j = 0; j < 34; j++)
     {
      a34 += (r[k - j].high + r[k - j].low) / 2;
      if(j == 4) a5 = a34 / 5;
     }
   const double ao = a5 - a34 / 34;
   Vote(ao < 0, ao > 0, aS, aB);
   const double mom = c - r[k - 10].close;
   Vote(mom < 0, mom > 0, aS, aB);
   const double hist = mc - sg[k], hist1 = e12[k - 1] - e26[k - 1] - sg[k - 1];
   Vote(hist < hist1, hist > hist1, aS, aB);
   const double sr = (stR[k] + stR[k - 1] + stR[k - 2]) / 3;
   Vote(sr < 20, sr > 80, aS, aB);
   double ch = c, cl = c, h26 = c, l26 = c;
   for(int j = 1; j < 26; j++)
     {
      const double cj = r[k - j].close;
      h26 = MathMax(h26, cj); l26 = MathMin(l26, cj);
      if(j == 13) { ch = h26; cl = l26; }
     }
   const double wr = 100 * Div(c - ch, ch - cl);
   Vote(wr < -80, wr > -20, aS, aB);
   double b30 = 0;
   for(int j = 0; j < 30; j++)
      b30 += bb[k - j];
   Vote(b30 < 0, b30 > 0, aS, aB);
   double bs = 0, ts = 0, a7 = 0, a14 = 0;
   for(int j = 0; j < 28; j++)
     {
      bs += bp[k - j]; ts += tr[k - j];
      if(j == 6)  a7 = Div(bs, ts);
      if(j == 13) a14 = Div(bs, ts);
     }
   const double uo = 100 * (4 * a7 + 2 * a14 + Div(bs, ts)) / 7;
   Vote(uo < 30, uo > 70, aS, aB);

//=== B. Durchschnitte
   double ma[17];
   ma[0] = e5[k];   ma[1] = s5;    ma[2] = e10[k];  ma[3] = s10;    ma[4] = e20[k];   ma[5] = s20;    ma[6] = e30[k];  ma[7] = s30;
   ma[8] = e50[k];  ma[9] = s50;   ma[10] = e100[k]; ma[11] = s100; ma[12] = e200[k]; ma[13] = s200;
   ma[14] = (h26 + l26) / 2;                             // Ichimoku-Basislinie (aus Schlusskursen, wie im Original)
   ma[15] = Div(vz, vv);
   double hull = 0;                                      // Hull 9
   for(int m = 0; m < 3; m++)
     {
      double w4 = 0, w9 = 0;
      for(int j = 0; j < 9; j++)
        {
         const double cj = r[k - m - j].close;
         if(j < 4) w4 += cj * (4 - j);
         w9 += cj * (9 - j);
        }
      hull += (2 * w4 / 10 - w9 / 45) * (3 - m);
     }
   ma[16] = hull / 6;
   for(int j = 0; j < 17; j++)
      Vote(c < ma[j], c > ma[j], bS, bB);

//=== C. Pivots
   double R[3], S[3], R1[3], S1[3];
   for(int a = 0; a < 4; a++)
     {
      Pivot(k, a, R, S);
      Pivot(k - 1, a, R1, S1);
      const bool s = (c < S[0] && !Cross(c, S[1], c1, S1[1])) || (c < S[1] && !Cross(c, S[2], c1, S1[2])) || (c < S[2] && !Cross(h, S[2], r[k - 1].high, S1[2]));
      const bool b = (c > R[0] && !Cross(c, R[1], c1, R1[1])) || (c > R[1] && !Cross(c, R[2], c1, R1[2])) || (c > R[2] && !Cross(l, R[2], r[k - 1].low, R1[2]));
      Vote(s, b, cS, cB);
     }

//=== Ergebnis
   zs[k] = aS + bS + cS;
   zb[k] = aB + bB + cB;
   oo[k] = aB - aS;
   om[k] = bB - bS;
   op[k] = cB - cS;
// Mehr als 5 von 10 Punkten = mehr als 16 von 32 Stimmen; "crossunder 7,5" = Rückgang von mindestens 24 auf unter 24
   if(zs[k] > zb[k] && zs[k] > 16)
      st[k] = (aS > aB && bS > bB && cS > cB && !(zs[k] < 24 && zs[k - 1] >= 24)) ? -2 : -1;
   if(zb[k] > zs[k] && zb[k] > 16)
      st[k] = (aB > aS && bB > bS && cB > cS && !(zb[k] < 24 && zb[k - 1] >= 24)) ? 2 : 1;
   if(k > 0 && (st[k] > 0) == (st[k - 1] > 0) && (st[k] < 0) == (st[k - 1] < 0))
      seit[k] = seit[k - 1];
  }

// Kurse selbst laden (andere Symbole und Zeitebenen). ab > 0: Verlauf muss bis dahin zurückreichen
bool CTa::Load(const int anzahl, const datetime ab)
  {
   MqlRates x[];
   int von = 0;
   if(n > 0)
     {
      const int m = CopyRates(sym, tf, 0, 10, x);
      if(m <= 0)
         return(false);
      int j = 0;
      while(j < m && x[j].time != r[n - 1].time)
         j++;
      if(j < m)                                          // anschließen: letzte Kerze erneuern, neue anhängen
        {
         von = n - 1;
         n = von + m - j;
         ArrayResize(r, n, 1000);
         for(int i = 0; i < m - j; i++)
            r[von + i] = x[j + i];
         Size(n);
         for(int k = von; k < n; k++)
            Calc(k);
         return(true);
        }
     }
   int want = anzahl;
   if(ab > 0)
     {
      const int da = Bars(sym, tf, ab, D'2100.01.01');
      if(da <= 0)
         return(false);                                  // Verlauf wird noch geladen
      want = MathMax(want, da + VORLAUF + 500);
     }
   const int m = CopyRates(sym, tf, 0, want, x);
   if(m <= 0 || (!SeriesInfoInteger(sym, tf, SERIES_SYNCHRONIZED) && !MQLInfoInteger(MQL_TESTER)))
      return(false);
   n = m;
   ArrayResize(r, n, 1000);
   for(int i = 0; i < n; i++)
      r[i] = x[i];
   Size(n);
   for(int k = 0; k < n; k++)
      Calc(k);
   return(true);
  }

int CTa::Fertig(const datetime bis)
  {
   const int ps = PeriodSeconds(tf);
   int a = 0, b = n - 1, z = -1;
   while(a <= b)
     {
      const int m = (a + b) / 2;
      if(r[m].time + ps <= bis) { z = m; a = m + 1; }
      else b = m - 1;
     }
   return(z);
  }

//+------------------------------------------------------------------+
//| Geschätzte Liquidations-Level, gerechnet auf Stundenkerzen       |
//+------------------------------------------------------------------+
#define LQ_N     1843          // Preisfächer zu 0,25 %: vom Zehntel bis zum Zehnfachen des ersten Kurses
#define LQ_DATEI "TAH-OI-BTC.csv"
class CLiq
  {
public:
   int               n;                                  // verarbeitete Stundenkerzen
   bool              oi, fehlt;                          // rechnet mit Open Interest / Open Interest gewünscht, aber keine Datei
   long              oiEnde;                             // letzter Zeitpunkt in der Datei (UTC)
   double            L[LQ_N], S[LQ_N];
   long              zu[], tL[], tS[];                   // Kerzenschluss, letzte Long- und Short-Liquidation bis dahin
   double            pL[], pS[];                         // Preis des geholten Randes (für die Punkte im Chart)
   datetime          start;
   void              Neu(const datetime ab);
   bool              Load(const datetime jetzt);         // alle Stundenkerzen, die bis "jetzt" geschlossen sind
   int               Lage(const datetime bis, const long fenster);
   double            Preis(const int b) { return(m_c0 * MathExp((b + 0.5) * m_lg)); }
   int               Fach(const double p) { return((int)MathMax(0, MathMin(LQ_N - 1, MathFloor(MathLog(p / m_c0) / m_lg)))); }
   double            kurs;
private:
   double            m_c0, m_lg, m_vor, m_f;
   long              m_t[];
   double            m_q[];
   void              Datei();
   double            Oi(const datetime server);
   void              Kerze(const MqlRates &r);
  };

// Sommerzeit der EU: letzter Sonntag im März bis letzter Sonntag im Oktober, 01:00 UTC
bool Sommer(const datetime utc)
  {
   MqlDateTime d;
   TimeToStruct(utc, d);
   if(d.mon < 3 || d.mon > 10) return(false);
   if(d.mon > 3 && d.mon < 10) return(true);
   MqlDateTime e = d;
   e.day = 31; e.hour = 1; e.min = 0; e.sec = 0;
   datetime x = StructToTime(e);
   TimeToStruct(x, e);
   x -= e.day_of_week * 86400;
   return(d.mon == 3 ? utc >= x : utc < x);
  }

void CLiq::Neu(const datetime ab)
  {
   n = 0;
   start = ab;
   m_c0 = 0;
   m_lg = MathLog(1.0025);
   m_f = MathPow(0.5, 1.0 / 24 / 14);                    // Halbwertszeit 14 Tage
   m_vor = 0;
   kurs = 0;
   ArrayInitialize(L, 0);
   ArrayInitialize(S, 0);
   ArrayResize(zu, 0, 1000); ArrayResize(tL, 0, 1000); ArrayResize(tS, 0, 1000); ArrayResize(pL, 0, 1000); ArrayResize(pS, 0, 1000);
   ArrayResize(m_t, 0); ArrayResize(m_q, 0);
   oiEnde = 0;
   string s = _Symbol;
   StringToUpper(s);
   const bool btc = (StringFind(s, "BTC") >= 0 || StringFind(s, "XBT") >= 0);
   const bool will = (InpLqQuelle == LQ_OI || (InpLqQuelle == LQ_AUTO && btc));
   if(will)
      Datei();
   oi = (ArraySize(m_t) > 0);
   fehlt = (will && !oi);
  }

void CLiq::Datei()                                       // Zeilen: Zeit UTC in Sekunden;Open Interest in BTC
  {
   const int f = FileOpen(LQ_DATEI, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(f == INVALID_HANDLE)
      return;
   int k = 0;
   while(!FileIsEnding(f))
     {
      const string z = FileReadString(f);
      const int p = StringFind(z, ";");
      if(p < 1)
         continue;
      const long t = StringToInteger(StringSubstr(z, 0, p));
      const double q = StringToDouble(StringSubstr(z, p + 1));
      if(t <= oiEnde || q <= 0)
         continue;
      ArrayResize(m_t, k + 1, 20000);
      ArrayResize(m_q, k + 1, 20000);
      m_t[k] = t;
      m_q[k++] = q;
      oiEnde = t;
     }
   FileClose(f);
  }

double CLiq::Oi(const datetime server)
  {
   datetime u = server - InpLqUtc * 3600;
   if(Sommer(u))
      u -= 3600;
   int a = 0, b = ArraySize(m_t) - 1;
   while(a <= b)
     {
      const int m = (a + b) / 2;
      if(m_t[m] == (long)u) return(m_q[m]);
      if(m_t[m] < (long)u) a = m + 1;
      else b = m - 1;
     }
   return(0);
  }

void CLiq::Kerze(const MqlRates &r)
  {
   static const double hebel[5] = {5, 10, 25, 50, 100}, gew[5] = {0.10, 0.30, 0.30, 0.20, 0.10};
   if(m_c0 == 0)
     {
      m_c0 = r.close / 10;
      kurs = r.close;
     }
   const int bl = Fach(r.low), bh = Fach(r.high), bc = Fach(kurs);
   double mL = 0, mS = 0, xL = 0, xS = 0;
   for(int b = MathMax(0, bc - 60); b <= bc; b++) { mL = MathMax(mL, L[b]); if(b >= bl) xL = MathMax(xL, L[b]); }
   for(int b = MathMax(0, bc - 60) - 1; b >= bl; b--) xL = MathMax(xL, L[b]);
   for(int b = bc; b <= MathMin(LQ_N - 1, bc + 60); b++) { mS = MathMax(mS, S[b]); if(b <= bh) xS = MathMax(xS, S[b]); }
   for(int b = bc + 61; b <= bh; b++) xS = MathMax(xS, S[b]);
   const bool eL = (mL > 0 && xL >= InpLqGross / 100 * mL), eS = (mS > 0 && xS >= InpLqGross / 100 * mS);
   ArrayResize(zu, n + 1, 5000); ArrayResize(tL, n + 1, 5000); ArrayResize(tS, n + 1, 5000); ArrayResize(pL, n + 1, 5000); ArrayResize(pS, n + 1, 5000);
   zu[n] = (long)r.time + 3600;
   tL[n] = eL ? zu[n] : n > 0 ? tL[n - 1] : 0;
   tS[n] = eS ? zu[n] : n > 0 ? tS[n - 1] : 0;
   pL[n] = eL ? r.low : 0;
   pS[n] = eS ? r.high : 0;
   n++;
   double d = 0, f = m_f;
   if(oi)
     {
      const double q = Oi(r.time);
      if(q > 0)
        {
         if(m_vor > 0)
           {
            if(q < m_vor) f *= q / m_vor;                // Positionen wurden geschlossen
            else          d = (q - m_vor) * r.close;
           }
         m_vor = q;
        }
     }
   else
      d = (double)r.tick_volume;
   for(int b = 0; b < LQ_N; b++)
     {
      L[b] = (b >= bl) ? 0 : L[b] * f;
      S[b] = (b <= bh) ? 0 : S[b] * f;
     }
   if(d > 0)
     {
      const double e = (r.high + r.low + r.close) / 3;
      for(int j = 0; j < 5; j++)
        {
         L[Fach(e * (1 - 1 / hebel[j] + 0.004))] += d * gew[j];
         S[Fach(e * (1 + 1 / hebel[j] - 0.004))] += d * gew[j];
        }
     }
   kurs = r.close;
  }

bool CLiq::Load(const datetime jetzt)
  {
   MqlRates r[];
   const datetime ab = (n > 0) ? (datetime)zu[n - 1] : start;
   if(n > 0 && ab + 3600 > jetzt)
      return(true);
   const int m = CopyRates(_Symbol, PERIOD_H1, ab, jetzt, r);
   if(m <= 0 || (!SeriesInfoInteger(_Symbol, PERIOD_H1, SERIES_SYNCHRONIZED) && !MQLInfoInteger(MQL_TESTER)))
      return(n > 0 && m >= 0);
   for(int i = 0; i < m; i++)
      if(r[i].time >= ab && r[i].time + 3600 <= jetzt)
         Kerze(r[i]);
   return(n > 0);
  }

int CLiq::Lage(const datetime bis, const long fenster)
  {
   int a = 0, b = n - 1, z = -1;
   while(a <= b)
     {
      const int m = (a + b) / 2;
      if(zu[m] <= (long)bis) { z = m; a = m + 1; }
      else b = m - 1;
     }
   if(z < 0)
      return(0);
   return(((long)bis - tL[z] <= fenster ? 1 : 0) + ((long)bis - tS[z] <= fenster ? 2 : 0));
  }

//+------------------------------------------------------------------+
//| Globale Werte                                                    |
//+------------------------------------------------------------------+
double B0[], B1[], B2[], B3[], B4[], B5[], B6[], B7[], B8[], B9[], B10[], B11[], B12[], B13[];
struct SMeth { int sig, hoch; bool reihe; double abstand, adx; int bos, liq; };
#define ANZ_ME 9
const string g_mName[ANZ_ME] = {"Eigene Einstellung", "V1: STRONG", "V2: höhere TF + Abstand", "Kaskade", "Kaskade in Reihe", "BOS + höhere TF", "TA + frischer BOS", "Liquidation: Umkehr", "Liquidation: Schwung"};
SMeth    g_m[ANZ_ME];
int      g_me = 2;             // aktive Methode
CTa      g_h[4];               // höhere Zeitebenen: 0 = für eine einzelne (wie V2), 1 bis 3 = Kette
int      g_kette = 0;          // Länge der Kette
CTa      g_liste[8];
int      g_listeN = 0;
CLiq     g_lq;
bool     g_warten = false;     // Verlauf der höheren Zeitebenen fehlt noch
bool     g_nachholen = false;
double   bHi[], bLo[];         // letztes bestätigtes Hoch und Tief
int      bDir[], bBar[], bFrei[];
CTa      g_ta;                 // Chart
CTa      g_tab;                // TA-Tabelle, wenn sie etwas anderes zeigt als der Chart
bool     g_eigen = false;
int      g_off = 0;            // Kerze k hier = Kerze k+g_off im Chart
int      g_done = -1;          // letzte ausgewertete geschlossene Kerze
bool     g_draw = false;
bool     g_neu = true;
string   g_pre = "";
string   g_kurz = "TA Helper V3";
int      g_klein = 0;          // Bits: 1 TA, 2 Backtest, 4 Methoden minimiert, 8 alles ausgeblendet
datetime g_alarm = 0;
string   g_taAlt = "";
int      g_auf[];              // angeklickte alte Signale (Nummern in g_tr)

struct STrade
  {
   int               sig, bar, exitBar, dir, res;        // Signalkerze, Einstieg, Ausstieg (-1 = offen), Richtung, 1/-1
   bool              strong;
   double            entry, sl, tp;
  };
STrade   g_tr[];
double   g_rr[];               // RR-Stufen, 0 = Einstellung der Boxen
double   g_tpL[];              // TP-Linien
struct SStat { bool in; int dir, n, win; double entry, sl, tp, kost, brutto, netto; };
SStat    g_stat[];             // RR-Stufen der aktiven Methode
SStat    g_mst[ANZ_ME];        // jede Methode mit dem Ziel der Boxen
struct SFolge { uchar e[]; };
SFolge   g_fo[13], g_mfo[ANZ_ME];                        // Ergebnisse der Reihe nach (1 Gewinn, 0 Verlust)

ENUM_TIMEFRAMES TfVon(string s)
  {
   StringTrimLeft(s);
   StringTrimRight(s);
   StringToUpper(s);
   const ENUM_TIMEFRAMES a[] = {PERIOD_M1, PERIOD_M2, PERIOD_M3, PERIOD_M4, PERIOD_M5, PERIOD_M6, PERIOD_M10, PERIOD_M12, PERIOD_M15, PERIOD_M20, PERIOD_M30,
                                PERIOD_H1, PERIOD_H2, PERIOD_H3, PERIOD_H4, PERIOD_H6, PERIOD_H8, PERIOD_H12, PERIOD_D1, PERIOD_W1
                               };
   for(int i = 0; i < ArraySize(a); i++)
      if(TfName(a[i]) == s)
         return(a[i]);
   return(PERIOD_CURRENT);
  }
string TfName(const ENUM_TIMEFRAMES tf) { return(StringSubstr(EnumToString(tf == PERIOD_CURRENT ? _Period : tf), 7)); }

string ZustandText(const int s)
  {
   return(s == 2 ? "STRONG BUY" : s == 1 ? "BUY" : s == -1 ? "SELL" : s == -2 ? "STRONG SELL" : "NEUTRAL");
  }
color ZustandFarbe(const int s)
  {
   return(s == 2 ? C'19,160,40' : s == 1 ? C'62,142,66' : s == -1 ? C'205,68,68' : s == -2 ? C'225,20,20' : C'96,100,112');
  }

//+------------------------------------------------------------------+
//| Start und Ende                                                   |
//+------------------------------------------------------------------+
void Meth(const int m, const int sig, const int hoch, const bool reihe, const double abstand, const double adx, const int bos, const int liq)
  {
   g_m[m].sig = sig; g_m[m].hoch = hoch; g_m[m].reihe = reihe; g_m[m].abstand = abstand; g_m[m].adx = adx; g_m[m].bos = bos; g_m[m].liq = liq;
  }
int Liste(const string s, const int max, double &a[])
  {
   string x[];
   const int m = StringSplit(s, ',', x);
   int n = ArraySize(a);
   const int ab = n;
   for(int i = 0; i < m && n - ab < max; i++)
     {
      const double v = StringToDouble(x[i]);
      if(v <= 0)
         continue;
      ArrayResize(a, n + 1);
      a[n++] = v;
     }
   return(n);
  }
string Gv(const string was) { return("TAH3." + was + "." + IntegerToString(ChartID())); }

int OnInit()
  {
   NaN = MathArcsin(2.0);
   if(InpRR <= 0 || InpSlAtr <= 0 || InpSlSwing < 1 || InpBars < 1 || InpF1 < 0 || InpF1 > 3 || InpBosN < 1 || InpLqFenster < 1 || InpLqGross <= 0)
     {
      Print(g_kurz, ": Bitte RR, Stop, Kerzenzahl, Zeitebenen (0 bis 3), BOS und Liquidation prüfen.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   SetIndexBuffer(0, B0, INDICATOR_DATA);   SetIndexBuffer(1, B1, INDICATOR_DATA);   SetIndexBuffer(2, B2, INDICATOR_DATA);
   SetIndexBuffer(3, B3, INDICATOR_DATA);   SetIndexBuffer(4, B4, INDICATOR_DATA);   SetIndexBuffer(5, B5, INDICATOR_DATA);
   SetIndexBuffer(6, B6, INDICATOR_DATA);   SetIndexBuffer(7, B7, INDICATOR_DATA);   SetIndexBuffer(8, B8, INDICATOR_DATA);
   SetIndexBuffer(9, B9, INDICATOR_DATA);   SetIndexBuffer(10, B10, INDICATOR_DATA); SetIndexBuffer(11, B11, INDICATOR_DATA);
   SetIndexBuffer(12, B12, INDICATOR_DATA); SetIndexBuffer(13, B13, INDICATOR_DATA);
   const string namen[ANZ_BUF] = {"Long-Signal", "Short-Signal", "Zustand", "Stimmen Buy", "Stimmen Sell", "Stop-Loss", "ATR 14", "Pivots", "Oszillatoren", "Durchschnitte",
                                  "Höhere Zeitebene", "Signal ohne Filter", "Strukturbruch", "Liquidation"
                                 };
   for(int p = 0; p < ANZ_BUF; p++)
     {
      PlotIndexSetInteger(p, PLOT_DRAW_TYPE, DRAW_NONE);
      PlotIndexSetString(p, PLOT_LABEL, namen[p]);
      PlotIndexSetDouble(p, PLOT_EMPTY_VALUE, EMPTY_VALUE);
     }
   IndicatorSetString(INDICATOR_SHORTNAME, g_kurz);
   IndicatorSetInteger(INDICATOR_DIGITS, _Digits);

//--- Methoden
   Meth(ME_EIGEN,    InpSignal, InpF1, InpF1Reihe, InpF2, InpF3, InpF4, InpF5);
   Meth(ME_V1,       TS_STRONG, 0, false, 0,   0, FB_AUS, FL_AUS);
   Meth(ME_V2,       TS_STRONG, 1, false, 1.5, 0, FB_AUS, FL_AUS);
   Meth(ME_KASKADE,  TS_STRONG, 3, false, 0,   0, FB_AUS, FL_AUS);
   Meth(ME_REIHE,    TS_STRONG, 3, true,  0,   0, FB_AUS, FL_AUS);
   Meth(ME_BOS,      TS_BOS,    1, false, 0,   0, FB_AUS, FL_AUS);
   Meth(ME_TABOS,    TS_STRONG, 1, false, 0,   0, FB_FRISCH, FL_AUS);
   Meth(ME_LIQGEGEN, TS_STRONG, 0, false, 0,   0, FB_AUS, FL_GEGEN);
   Meth(ME_LIQMIT,   TS_STRONG, 0, false, 0,   0, FB_AUS, FL_MIT);
   g_me = (int)InpMethode;

//--- höhere Zeitebenen
   g_ta.Init(_Symbol, _Period);
   g_kette = 0;
   string x[];
   const int ps = PeriodSeconds(_Period);
   const int m = StringSplit(InpKette == "" ? "M5, M15, H1, H4, D1" : InpKette, ',', x);
   for(int i = 0; i < m && g_kette < 3; i++)
     {
      const ENUM_TIMEFRAMES t = TfVon(x[i]);
      if(t == PERIOD_CURRENT || PeriodSeconds(t) <= ps || (g_kette > 0 && PeriodSeconds(t) <= PeriodSeconds(g_h[g_kette].tf)))
         continue;
      g_h[++g_kette].Init(_Symbol, t);
     }
   g_h[0].Init(_Symbol, InpKette != "" && g_kette > 0 ? g_h[1].tf : HoehereTF());
   if(g_kette == 0)
      g_h[++g_kette].Init(_Symbol, g_h[0].tf);

   g_eigen = ((InpTaSym != "" && InpTaSym != _Symbol) || (InpTaTF != PERIOD_CURRENT && InpTaTF != _Period));
   if(g_eigen)
     {
      g_tab.Init(InpTaSym == "" ? _Symbol : InpTaSym, InpTaTF == PERIOD_CURRENT ? _Period : InpTaTF);
      if(!SymbolSelect(g_tab.sym, true))
         Print(g_kurz, ": Das Symbol ", g_tab.sym, " gibt es bei diesem Broker nicht. Die TA-Tabelle bleibt leer.");
     }
   g_listeN = 0;
   const int tn = StringSplit(InpTaListe, ',', x);
   for(int i = 0; i < tn && g_listeN < 8; i++)
     {
      const ENUM_TIMEFRAMES t = TfVon(x[i]);
      if(t != PERIOD_CURRENT)
         g_liste[g_listeN++].Init(g_eigen ? g_tab.sym : _Symbol, t);
     }
   ArrayResize(g_rr, 1);
   g_rr[0] = InpRR;                                      // Stufe 0 gehört zu den Boxen
   Liste(InpRRListe, 12, g_rr);
   ArrayResize(g_tpL, 0);
   if(InpTpLinien)
      Liste(InpTpListe, 10, g_tpL);

   g_draw = !InpOnlyCalc && !(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE));
   g_pre = "TAH3_" + IntegerToString((long)GetTickCount64()) + "_" + IntegerToString(MathRand()) + "_";
   g_done = -1;
   g_neu = true;
   g_taAlt = "";
   ArrayResize(g_auf, 0);
   if(g_draw)
     {
      g_klein = GlobalVariableCheck(Gv("Fenster")) ? (int)GlobalVariableGet(Gv("Fenster")) : 0;
      // angeklickte Methode merken, bis in den Eingaben eine andere gewählt wird
      if(InpKlick && GlobalVariableCheck(Gv("Methode")) && GlobalVariableCheck(Gv("Eingabe")) && (int)GlobalVariableGet(Gv("Eingabe")) == (int)InpMethode)
         g_me = MathMax(0, MathMin(ANZ_ME - 1, (int)GlobalVariableGet(Gv("Methode"))));
      if(InpCdShow && InpCdShift)
        {
         ChartSetInteger(0, CHART_SHIFT, true);
         if(ChartGetDouble(0, CHART_SHIFT_SIZE) < 20)
            ChartSetDouble(0, CHART_SHIFT_SIZE, 20);
        }
     }
   if(!MQLInfoInteger(MQL_TESTER) || g_draw)
      EventSetMillisecondTimer(500);
   return(INIT_SUCCEEDED);
  }

ENUM_TIMEFRAMES HoehereTF()
  {
   const int s = PeriodSeconds(_Period);
   if(s < 300)    return(PERIOD_M15);
   if(s < 900)    return(PERIOD_M30);
   if(s < 1800)   return(PERIOD_H1);
   if(s < 14400)  return(PERIOD_H4);
   if(s < 86400)  return(PERIOD_D1);
   return(s < 604800 ? PERIOD_W1 : PERIOD_MN1);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(!g_draw)
      return;
   ObjectsDeleteAll(0, g_pre);
   for(int i = 0; i < ArraySize(g_res); i++)
      ResourceFree(g_res[i]);
   ArrayResize(g_res, 0);
   if(reason == REASON_REMOVE)
     {
      GlobalVariableDel(Gv("Fenster"));
      GlobalVariableDel(Gv("Methode"));
      GlobalVariableDel(Gv("Eingabe"));
     }
   ChartRedraw();
  }

//+------------------------------------------------------------------+
//| Signale                                                          |
//+------------------------------------------------------------------+
int Vz(const double x) { return((x > 0) - (x < 0)); }

// Strukturbruch: Schluss über dem letzten bestätigten Hoch oder unter dem letzten bestätigten Tief. bFrei: 1 = Hoch, 2 = Tief noch nicht gebrochen
void Bos(const int k)
  {
   bHi[k] = (k > 0) ? bHi[k - 1] : 0;
   bLo[k] = (k > 0) ? bLo[k - 1] : 0;
   bDir[k] = (k > 0) ? bDir[k - 1] : 0;
   bBar[k] = (k > 0) ? bBar[k - 1] : -9999;
   bFrei[k] = (k > 0) ? bFrei[k - 1] : 0;
   const int p = k - InpBosN;
   if(p >= InpBosN)
     {
      bool h = true, l = true;
      for(int j = p - InpBosN; j <= k && (h || l); j++)
        {
         if(g_ta.r[j].high > g_ta.r[p].high) h = false;
         if(g_ta.r[j].low < g_ta.r[p].low)   l = false;
        }
      if(h) { bHi[k] = g_ta.r[p].high; bFrei[k] |= 1; }
      if(l) { bLo[k] = g_ta.r[p].low;  bFrei[k] |= 2; }
     }
   if((bFrei[k] & 1) != 0 && g_ta.r[k].close > bHi[k]) { bDir[k] = 1;  bBar[k] = k; bFrei[k] &= ~1; }
   if((bFrei[k] & 2) != 0 && g_ta.r[k].close < bLo[k]) { bDir[k] = -1; bBar[k] = k; bFrei[k] &= ~2; }
  }

struct SLage { int hz[4]; long hs[4]; int liq; };        // Lage an einer Kerze: Zustand der höheren Zeitebenen und seit wann, Liquidation

void Lage(const int k, SLage &a)
  {
   const datetime zu = g_ta.r[k].time + PeriodSeconds();
   for(int h = 0; h <= g_kette; h++)
     {
      const int m = g_h[h].Fertig(zu);
      a.hz[h] = (m >= VORLAUF) ? g_h[h].st[m] : 0;
      a.hs[h] = (m >= VORLAUF) ? g_h[h].seit[m] : 0;
     }
   a.liq = g_lq.Lage(zu, (long)InpLqFenster * PeriodSeconds());
  }

int SignalVon(const int k, const int me, const SLage &a)
  {
   const SMeth m = g_m[me];
   const int s = g_ta.st[k], v = g_ta.st[k - 1];
   int d = 0;
   if(m.sig == TS_STRONG)
      d = (MathAbs(s) == 2 && v != s) ? s / 2 : 0;
   else
      if(m.sig == TS_ALLE)
         d = (Vz(s) != Vz(v)) ? Vz(s) : 0;
      else
         d = (bBar[k] == k) ? bDir[k] : 0;
   if(d == 0)
      return(0);
   if(m.hoch == 1 && a.hz[0] * d <= 0)
      return(0);
   if(m.hoch > 1)
      for(int h = 1; h <= MathMin(m.hoch, g_kette); h++)
        {
         if(a.hz[h] * d <= 0)
            return(0);
         if(m.reihe && h > 1 && a.hs[h] > a.hs[h - 1])   // die höhere muss zuerst gedreht haben
            return(0);
        }
   if(m.abstand > 0 && MathAbs(g_ta.r[k].close - g_ta.e20[k]) > m.abstand * g_ta.atr[k])
      return(0);
   if(m.adx > 0 && g_ta.adx[k] < m.adx)
      return(0);
   if(m.bos != FB_AUS && (bDir[k] != d || (m.bos == FB_FRISCH && k - bBar[k] > InpBosFrisch)))
      return(0);
   if(m.liq != FL_AUS && (a.liq & ((m.liq == FL_GEGEN) == (d > 0) ? 1 : 2)) == 0)
      return(0);
   return(d);
  }

double StopPreis(const int k, const int dir)
  {
   const double a = g_ta.atr[k];
   double x = (dir > 0) ? g_ta.r[k].low : g_ta.r[k].high;
   if(InpSlArt == TL_ATR)
      return(NormalizeDouble(g_ta.r[k].close - dir * InpSlAtr * a, _Digits));
   if(InpSlArt == TL_SWING)
      for(int j = k - InpSlSwing + 1; j < k; j++)
         if(j >= 0)
            x = (dir > 0) ? MathMin(x, g_ta.r[j].low) : MathMax(x, g_ta.r[j].high);
   return(NormalizeDouble(x - dir * InpSlPuffer * a, _Digits));
  }

void Ausgabe(const int k)
  {
   const int i = k + g_off;
   B0[i] = B1[i] = 0;
   B2[i] = g_ta.st[k];
   B3[i] = g_ta.zb[k];
   B4[i] = g_ta.zs[k];
   B5[i] = EMPTY_VALUE;
   B6[i] = MathIsValidNumber(g_ta.atr[k]) ? g_ta.atr[k] : EMPTY_VALUE;
   B7[i] = g_ta.op[k];
   B8[i] = g_ta.oo[k];
   B9[i] = g_ta.om[k];
   B10[i] = B11[i] = B12[i] = B13[i] = 0;
   if(k < VORLAUF)
      return;
   B12[i] = bDir[k];
   B11[i] = (MathAbs(g_ta.st[k]) == 2 && g_ta.st[k - 1] != g_ta.st[k]) ? g_ta.st[k] / 2 : 0;
   if(g_warten)
     {
      B10[i] = EMPTY_VALUE;                              // unbekannt, noch kein Signal
      return;
     }
   SLage a;
   Lage(k, a);
   B10[i] = a.hz[0];
   B13[i] = a.liq;
   const int s = SignalVon(k, g_me, a);
   if(s == 0)
      return;
   B5[i] = StopPreis(k, s);
   if(s > 0) B0[i] = 1;
   else      B1[i] = 1;
  }

//+------------------------------------------------------------------+
//| Gedachte Trades: RR-Stufen der aktiven Methode, alle Methoden    |
//+------------------------------------------------------------------+
void Merke(SFolge &f, const bool gewinn)
  {
   const int n = ArraySize(f.e);
   ArrayResize(f.e, n + 1, 500);
   f.e[n] = gewinn ? 1 : 0;
  }

// Eine Stufe an der geschlossenen Kerze k. Rückgabe: 1 = Trade beendet (bit), 2 = neuer Trade
int Schritt(const int k, SStat &s, SFolge &f, const double rr, const int sig, const double sl)
  {
   int was = 0;
   if(s.in)
     {
      const double h = g_ta.r[k].high, l = g_ta.r[k].low;
      const bool a = (s.dir > 0) ? l <= s.sl : h >= s.sl, b = (s.dir > 0) ? h >= s.tp : l <= s.tp;
      if(a || b)
        {
         s.in = false;
         s.n++;
         if(!a)
            s.win++;
         s.brutto += a ? -1 : rr;
         s.netto  += (a ? -1 : rr) - s.kost;
         Merke(f, !a);
         was |= a ? 4 : 1;
        }
     }
   if(s.in || sig == 0 || k + 1 >= g_ta.n)
      return(was);
   const double e = g_ta.r[k + 1].open, risk = (e - sl) * sig;
   if(risk < _Point)                                     // Kurslücke über den Stop hinaus: kein Trade
      return(was);
   s.in = true;
   s.dir = sig;
   s.entry = e;
   s.sl = sl;
   s.tp = NormalizeDouble(e + sig * rr * risk, _Digits);
   s.kost = (g_ta.r[k + 1].spread * _Point + e * InpGebuehr / 100) / risk;
   return(was | 2);
  }

void Trades(const int k)                                 // k ist eine geschlossene Kerze
  {
   const int i = k + g_off, sig = (B0[i] > 0) ? 1 : (B1[i] > 0) ? -1 : 0;
   for(int s = 0; s < ArraySize(g_stat); s++)
     {
      const int was = Schritt(k, g_stat[s], g_fo[s], g_rr[s], sig, B5[i]);
      if(s > 0)
         continue;
      if((was & 5) != 0)
        {
         const int t = ArraySize(g_tr) - 1;
         g_tr[t].exitBar = k;
         g_tr[t].res = (was & 4) != 0 ? -1 : 1;
        }
      if((was & 2) != 0)
        {
         const int t = ArraySize(g_tr);
         ArrayResize(g_tr, t + 1, 500);
         g_tr[t].sig = k;
         g_tr[t].bar = k + 1;
         g_tr[t].exitBar = -1;
         g_tr[t].res = 0;
         g_tr[t].dir = sig;
         g_tr[t].strong = (g_ta.st[k] * sig == 2);
         g_tr[t].entry = g_stat[0].entry;
         g_tr[t].sl = g_stat[0].sl;
         g_tr[t].tp = g_stat[0].tp;
        }
     }
   if(!g_draw || !InpMvShow)
      return;
   SLage a;
   Lage(k, a);
   for(int m = 0; m < ANZ_ME; m++)
     {
      const int d = SignalVon(k, m, a);
      if(d != 0 || g_mst[m].in)
         Schritt(k, g_mst[m], g_mfo[m], InpRR, d, d != 0 ? StopPreis(k, d) : 0);
     }
  }

void TradesNeu()                                         // alles von vorn: nach dem Laden oder einem Wechsel der Methode
  {
   ArrayResize(g_tr, 0, 500);
   ArrayResize(g_auf, 0);
   ArrayResize(g_stat, ArraySize(g_rr));
   ZeroMemory(g_stat);
   ZeroMemory(g_mst);
   for(int s = 0; s < 13; s++)
      ArrayResize(g_fo[s].e, 0, 500);
   for(int m = 0; m < ANZ_ME; m++)
      ArrayResize(g_mfo[m].e, 0, 500);
   g_done = VORLAUF - 1;
   g_neu = true;
  }

void Nachholen()                                         // höhere Zeitebenen sind jetzt da oder die Methode hat gewechselt
  {
   g_nachholen = false;
   for(int k = 0; k < g_ta.n; k++)
      Ausgabe(k);
   TradesNeu();
   while(g_done < g_ta.n - 2)
      Trades(++g_done);
  }

bool HoehereLaden()                                      // true = alles da
  {
   bool ok = true;
   for(int h = 0; h <= g_kette; h++)
      ok = g_h[h].Load(1000, g_ta.r[0].time) && ok;
   return(g_lq.Load(g_ta.r[g_ta.n - 1].time) && ok);
  }

//+------------------------------------------------------------------+
//| Berechnung                                                       |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated, const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[], const long &volume[], const int &spread[])
  {
   if(rates_total < VORLAUF + 10)
      return(0);
   int von = prev_calculated - 1;
   const bool neuStart = (prev_calculated <= 0 || g_done < 0);
   if(neuStart)
     {
      g_off = MathMax(0, rates_total - InpBars - VORLAUF - 500);
      g_alarm = time[rates_total - 1];                   // beim Laden keine alten Signale melden
      ArrayInitialize(B0, 0);  ArrayInitialize(B1, 0);  ArrayInitialize(B2, 0);  ArrayInitialize(B3, 0);  ArrayInitialize(B4, 0);
      ArrayInitialize(B5, EMPTY_VALUE);  ArrayInitialize(B6, EMPTY_VALUE);  ArrayInitialize(B7, 0);  ArrayInitialize(B8, 0);  ArrayInitialize(B9, 0);
      ArrayInitialize(B10, 0); ArrayInitialize(B11, 0); ArrayInitialize(B12, 0); ArrayInitialize(B13, 0);
      for(int h = 0; h < 4; h++)
         g_h[h].n = 0;
      g_lq.Neu(time[g_off] - 90 * 86400);                // 90 Tage Anlauf für die Level
      g_warten = false;
      g_nachholen = false;
      TradesNeu();
      von = g_off;
     }
   const int n = rates_total - g_off;
   ArrayResize(g_ta.r, n, 1000);
   g_ta.Size(n);
   g_ta.n = n;
   ArrayResize(bHi, n, 1000); ArrayResize(bLo, n, 1000); ArrayResize(bDir, n, 1000); ArrayResize(bBar, n, 1000); ArrayResize(bFrei, n, 1000);
   von = MathMax(von, g_off);
   for(int i = von; i < rates_total; i++)
     {
      const int k = i - g_off;
      g_ta.r[k].time = time[i];
      g_ta.r[k].open = open[i];
      g_ta.r[k].high = high[i];
      g_ta.r[k].low = low[i];
      g_ta.r[k].close = close[i];
      g_ta.r[k].tick_volume = tick_volume[i];
      g_ta.r[k].spread = spread[i];
      g_ta.Calc(k);
      Bos(k);
     }
   if(neuStart || g_warten || rates_total != prev_calculated)
     {
      const bool vorher = g_warten;
      g_warten = !HoehereLaden();                        // fehlt noch Verlauf, versucht es der Timer weiter
      if(vorher && !g_warten)
         g_nachholen = true;
     }
   for(int i = von; i < rates_total; i++)
      Ausgabe(i - g_off);
   if(g_nachholen)
      Nachholen();
   if(!g_warten && g_done < n - 2)
     {
      const int vorher = ArraySize(g_tr);
      while(g_done < n - 2)
         Trades(++g_done);
      g_neu = true;
      if(!neuStart && ArraySize(g_tr) > vorher)
         Alarm();
     }
   if(g_draw && g_neu)
      Zeichnen();
   return(rates_total);
  }

void Alarm()
  {
   const STrade t = g_tr[ArraySize(g_tr) - 1];
   const datetime bar = g_ta.r[t.bar].time;
   if(InpOnlyCalc || bar <= g_alarm || t.bar != g_ta.n - 1)
      return;
   g_alarm = bar;
   const string s = StringFormat("%s %s %s: %s, Entry %s, SL %s, TP %s (%s)", g_kurz, _Symbol, TfName(_Period), SigText(t), DoubleToString(t.entry, _Digits),
                                 DoubleToString(t.sl, _Digits), DoubleToString(t.tp, _Digits), g_mName[g_me]);
   if(InpAlPopup) Alert(s);
   if(InpAlPush)  SendNotification(s);
   if(InpAlMail)  SendMail(g_kurz + " " + _Symbol, s);
   if(InpAlTon)   PlaySound("alert.wav");
  }
string SigText(const STrade &t) { return((t.strong ? "STRONG " : "") + (t.dir > 0 ? "BUY" : "SELL")); }

//+------------------------------------------------------------------+
//| Zeichnen: Bilder                                                 |
//+------------------------------------------------------------------+
#define SCHRIFT "Segoe UI"
string g_res[];                // angelegte Bildressourcen
uint Argb(const color c) { return(ColorToARGB(c, 255)); }

color Misch(const color c, const color bg, const int transp)
  {
   const double a = 1.0 - MathMax(0, MathMin(100, transp)) / 100.0;
   int v = 0;
   for(int s = 0; s <= 16; s += 8)
      v |= (int)MathRound(((c >> s) & 255) * a + ((bg >> s) & 255) * (1.0 - a)) << s;
   return((color)v);
  }
color Grund() { return((color)ChartGetInteger(0, CHART_COLOR_BACKGROUND)); }
color Kontrast(const color bg) { return((bg & 255) + ((bg >> 8) & 255) + ((bg >> 16) & 255) > 384 ? C'40,40,40' : clrWhite); }

bool Res(const string name, const uint &px[], const int w, const int h)
  {
   if(!ResourceCreate(name, px, w, h, 0, 0, 0, COLOR_FORMAT_ARGB_NORMALIZE))
      return(false);
   for(int i = 0; i < ArraySize(g_res); i++)
      if(g_res[i] == name)
         return(true);
   const int n = ArraySize(g_res);
   ArrayResize(g_res, n + 1, 20);
   g_res[n] = name;
   return(true);
  }
string ResName(const string s) { return("::TAH3" + StringSubstr(g_pre, 5, 24) + s); }

// BUY/SELL-Schild mit Spitze, darunter (darüber) der Haken oder das X. res: 0 offen, 1 Gewinn, -1 Verlust
string Schild(const string text, const int dir, const int res)
  {
   const string name = ResName((dir > 0 ? "L" : "S") + IntegerToString(StringLen(text)) + IntegerToString(res + 1));
   for(int i = 0; i < ArraySize(g_res); i++)
      if(g_res[i] == name)
         return(name);
   uint tw = 0, th = 0;
   TextSetFont(SCHRIFT, -80, FW_BOLD);
   TextGetSize(text, tw, th);
   const int gap = 3, tip = 5, box = (int)th + 4, kreis = (res == 0) ? 0 : (int)th + 2, w = MathMax((int)tw + 10, kreis) | 1, mid = w / 2;
   const int h = gap + tip + box + (kreis > 0 ? 3 + kreis : 0);
   const uint fill = Argb(dir > 0 ? C'64,255,0' : C'255,0,0');
   uint px[];
   ArrayResize(px, w * h);
   ArrayInitialize(px, 0);
   for(int y = gap; y < gap + tip + box; y++)
     {
      const int half = (y < gap + tip) ? y - gap : mid, zeile = dir > 0 ? y : h - 1 - y;
      for(int x = mid - half; x <= mid + half; x++)
         px[zeile * w + x] = fill;
     }
   const int ty = gap + tip + box / 2;
   TextOut(text, mid, dir > 0 ? ty : h - 1 - ty, TA_CENTER | TA_VCENTER, px, w, h, Argb(dir > 0 ? clrBlack : clrWhite), COLOR_FORMAT_ARGB_NORMALIZE);
   if(kreis > 0)
     {
      const double rad = kreis / 2.0, my = dir > 0 ? h - rad : rad, mx = mid + 0.5;
      const uint cf = Argb(res > 0 ? C'8,153,129' : C'220,40,60'), ws = Argb(clrWhite);
      for(int y = 0; y < h; y++)
         for(int x = 0; x < w; x++)
           {
            const double a = (x + 0.5 - mx) / rad, b = (y + 0.5 - my) / rad;
            if(a * a + b * b > 1)
               continue;
            const double dick = 0.17;
            bool an;
            if(res > 0)
               an = Strecke(a, b, -0.45, 0.05, -0.12, 0.40) < dick || Strecke(a, b, -0.12, 0.40, 0.45, -0.35) < dick;
            else
               an = Strecke(a, b, -0.36, -0.36, 0.36, 0.36) < dick || Strecke(a, b, -0.36, 0.36, 0.36, -0.36) < dick;
            px[y * w + x] = an ? ws : cf;
           }
     }
   return(Res(name, px, w, h) ? name : "");
  }
double Strecke(const double x, const double y, const double x1, const double y1, const double x2, const double y2)
  {
   const double dx = x2 - x1, dy = y2 - y1;
   const double t = MathMax(0, MathMin(1, ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)));
   return(MathSqrt(MathPow(x - x1 - t * dx, 2) + MathPow(y - y1 - t * dy, 2)));
  }

//+------------------------------------------------------------------+
//| Zeichnen: Boxen                                                  |
//+------------------------------------------------------------------+
void Fest(const string n)
  {
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
  }
void Rechteck(const string n, const datetime t1, const double p1, const datetime t2, const double p2, const color c, const string tip)
  {
   ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, true);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, tip);
   Fest(n);
  }
void Linie(const string n, const datetime t1, const datetime t2, const double p, const color c, const ENUM_LINE_STYLE st, const int w, const string tip)
  {
   ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, tip);
   Fest(n);
  }
void Text(const string n, const datetime t, const double p, const string s, const color c, const ENUM_ANCHOR_POINT a)
  {
   ObjectCreate(0, n, OBJ_TEXT, 0, t, p);
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, SCHRIFT);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, a);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, "\n");
   Fest(n);
  }
datetime Zeit(const int k)                                // auch rechts von der letzten Kerze
  {
   return(k < g_ta.n ? g_ta.r[k].time : g_ta.r[g_ta.n - 1].time + (datetime)((long)(k - g_ta.n + 1) * PeriodSeconds()));
  }
string Pr(const double p) { return(DoubleToString(p, _Digits)); }

// Schild mit runden Ecken für Entry, SL und TP
string Plakette(const string text, const color bg, const color fg)
  {
   const string name = ResName("B" + IntegerToString(g_platz));
   g_platz = (g_platz + 1) % 400;
   uint tw = 0, th = 0;
   TextSetFont(SCHRIFT, -80, FW_NORMAL);
   TextGetSize(text, tw, th);
   const int w = (int)tw + 12, h = (int)th + 4;
   uint px[];
   ArrayResize(px, w * h);
   ArrayInitialize(px, Argb(bg));
   px[0] = px[w - 1] = px[(h - 1) * w] = px[h * w - 1] = 0;
   TextOut(text, w / 2, h / 2, TA_CENTER | TA_VCENTER, px, w, h, Argb(fg), COLOR_FORMAT_ARGB_NORMALIZE);
   return(Res(name, px, w, h) ? name : "");
  }
int g_platz = 0;

void Beschriften(const string n, const int l, const int r, const double p, const string s, const color bg, const color fg, const int innen)
  {
   if(InpBoxText == BTX_AUS)
      return;
   const bool rechts = (InpBoxText == BTX_RECHTS);
   const datetime t = Zeit(rechts ? r : (l + r) / 2);
   if(InpBoxText == BTX_TEXT || InpBoxText == BTX_INNEN)
     {
      Text(n, t, p, s, Kontrast(Grund()), InpBoxText == BTX_TEXT || innen == 0 ? ANCHOR_CENTER : innen > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
      return;
     }
   ObjectCreate(0, n, OBJ_BITMAP, 0, t, p);
   ObjectSetString(0, n, OBJPROP_BMPFILE, Plakette(s, bg, fg));
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, rechts ? ANCHOR_LEFT : ANCHOR_CENTER);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, s);
   Fest(n);
  }

bool Offen(const int i)                                  // angeklicktes altes Signal
  {
   for(int j = 0; j < ArraySize(g_auf); j++)
      if(g_auf[j] == i)
         return(true);
   return(false);
  }

int BoxRechts(const int i)                               // rechter Rand als Kerzennummer
  {
   const STrade t = g_tr[i];
   if(i != ArraySize(g_tr) - 1 && InpBoxArt != BOX_ALLE && !Offen(i))
      return(t.bar + MathMax(1, InpBoxBreit));
   return(t.exitBar < 0 ? g_ta.n - 1 + MathMax(1, InpBoxAkt) : MathMax(t.exitBar, t.bar + 1));
  }

void Boxen()
  {
   ObjectsDeleteAll(0, g_pre + "P");
   g_platz = 0;
   const int n = ArraySize(g_tr);
   if(!InpBoxShow || n == 0)
      return;
   const color bg = Grund(), hell = Kontrast(bg), ct = Misch(InpColTP, bg, InpTransp), cs = Misch(InpColSL, bg, InpTransp);
   for(int i = MathMax(0, n - InpBoxMax); i < n; i++)
     {
      const STrade t = g_tr[i];
      const bool akt = (i == n - 1), auf = Offen(i), offen = (t.exitBar < 0);
      const string p = g_pre + "P" + IntegerToString(i);
      const string tip = StringFormat("%s\nEntry %s\nSL %s\nTP %s (%.4gR)\n%s", SigText(t), Pr(t.entry), Pr(t.sl), Pr(t.tp), InpRR, offen ? "offen" : t.res > 0 ? "Ziel erreicht" : "Stop erreicht") +
                         (akt ? "" : auf ? "\nKlick: Box schließen" : "\nKlick: Box öffnen");
      const bool box = auf || !(InpBoxArt == BOX_LABELS || (!akt && (InpBoxArt == BOX_HAKEN || InpBoxArt == BOX_AKTUELL)));
      if(box)
        {
         const int r = BoxRechts(i);
         const datetime t1 = g_ta.r[t.bar].time, t2 = Zeit(r);
         if(InpBoxArt == BOX_STRICHE && !auf)
           {
            Linie(p + "a", t1, t2, t.tp, InpColTP, STYLE_SOLID, 2, tip);
            Linie(p + "b", t1, t2, t.sl, InpColSL, STYLE_SOLID, 2, tip);
           }
         else
           {
            Rechteck(p + "a", t1, t.entry, t2, t.tp, ct, tip);
            Rechteck(p + "b", t1, t.entry, t2, t.sl, cs, tip);
           }
         Linie(p + "c", t1, t2, t.entry, hell, STYLE_SOLID, 1, tip);
         if(akt || auf)
           {
            string tn = "TP";
            for(int j = 0; j < ArraySize(g_tpL); j++)
              {
               const string s = "TP" + IntegerToString(j + 1);
               if(MathAbs(g_tpL[j] - InpRR) < 1e-9)      // diese Stufe ist das Ziel der Box
                 {
                  tn = s;
                  continue;
                 }
               const double y = NormalizeDouble(t.entry + g_tpL[j] * (t.entry - t.sl), _Digits);
               Linie(p + "t" + IntegerToString(j), t1, t2, y, InpColTP, STYLE_DOT, 1, s + " " + Pr(y));
               Beschriften(p + "u" + IntegerToString(j), t.bar, r, y, s + (InpBoxPreis ? " " + Pr(y) : StringFormat(" %.4gR", g_tpL[j])), Misch(InpColTP, bg, 45), clrWhite, 0);
              }
            Beschriften(p + "x", t.bar, r, t.tp, tn + (InpBoxPreis ? " " + Pr(t.tp) : StringFormat(" %.4gR", InpRR)), InpColTP, clrWhite, t.dir);
            Beschriften(p + "z", t.bar, r, t.sl, "SL" + (InpBoxPreis ? " " + Pr(t.sl) : ""), C'214,40,57', clrWhite, -t.dir);
            Beschriften(p + "y", t.bar, r, t.entry, "Entry" + (InpBoxPreis ? " " + Pr(t.entry) : ""), hell, hell == clrWhite ? C'20,23,39' : clrWhite, -t.dir);
           }
        }
      if(akt || auf || InpBoxArt != BOX_AKTUELL)
        {
         ObjectCreate(0, p + "L", OBJ_BITMAP, 0, g_ta.r[t.sig].time, t.dir > 0 ? g_ta.r[t.sig].low : g_ta.r[t.sig].high);
         ObjectSetString(0, p + "L", OBJPROP_BMPFILE, Schild(SigText(t), t.dir, t.res));
         ObjectSetInteger(0, p + "L", OBJPROP_ANCHOR, t.dir > 0 ? ANCHOR_UPPER : ANCHOR_LOWER);
         ObjectSetInteger(0, p + "L", OBJPROP_ZORDER, 5);
         ObjectSetString(0, p + "L", OBJPROP_TOOLTIP, tip);
         Fest(p + "L");
        }
     }
  }

//+------------------------------------------------------------------+
//| Zeichnen: Liquidations-Level rechts vom Kurs, geholte als Punkt  |
//+------------------------------------------------------------------+
bool LqSicht() { return(InpLqImmer || (InpLqZeig && g_m[g_me].liq != FL_AUS)); }

void Level(const bool oben)
  {
   const int b0 = g_lq.Fach(g_lq.kurs), a = oben ? b0 + 1 : MathMax(0, b0 - 90), e = oben ? MathMin(LQ_N - 1, b0 + 90) : b0 - 1;
   double mx = 0;
   for(int b = a; b <= e; b++)
      mx = MathMax(mx, oben ? g_lq.S[b] : g_lq.L[b]);
   if(mx <= 0)
      return;
   int gew[];
   while(ArraySize(gew) < InpLqAnzahl)                   // stärkste zuerst, mindestens 0,8 % auseinander
     {
      int best = -1;
      double bw = mx * 0.2;
      for(int b = a; b <= e; b++)
        {
         const double w = oben ? g_lq.S[b] : g_lq.L[b];
         if(w < bw)
            continue;
         bool frei = true;
         for(int j = 0; j < ArraySize(gew); j++)
            frei = frei && MathAbs(gew[j] - b) > 3;
         if(frei) { best = b; bw = w; }
        }
      if(best < 0)
         break;
      const int k = ArraySize(gew);
      ArrayResize(gew, k + 1);
      gew[k] = best;
      const double w = (oben ? g_lq.S[best] : g_lq.L[best]) / mx, p = g_lq.Preis(best);
      const string n = g_pre + (oben ? "QO" : "QU") + IntegerToString(k);
      const string s = StringFormat("%s-Liquidationen (geschätzt)\n%s\nStärke %.0f %% des größten Levels", oben ? "Short" : "Long", Pr(p), 100 * w);
      Rechteck(n, Zeit(g_ta.n), p * 1.00125, Zeit(g_ta.n + 40), p / 1.00125, Misch(oben ? InpLqOben : InpLqUnten, Grund(), (int)(75 - 60 * w)), s);
     }
  }

void LevelZeichnen()
  {
   ObjectsDeleteAll(0, g_pre + "Q");
   if(!LqSicht() || g_lq.n == 0)
      return;
   Level(true);
   Level(false);
   int z = 0;
   for(int i = g_lq.n - 1; i > 0 && z < 60; i--)
      for(int s = 0; s < 2; s++)
        {
         const double p = s == 0 ? g_lq.pL[i] : g_lq.pS[i];
         if(p <= 0)
            continue;
         const string n = g_pre + "QP" + IntegerToString(z++);
         ObjectCreate(0, n, OBJ_ARROW, 0, (datetime)(g_lq.zu[i] - 3600), p);
         ObjectSetInteger(0, n, OBJPROP_ARROWCODE, 159);
         ObjectSetInteger(0, n, OBJPROP_WIDTH, 2);
         ObjectSetInteger(0, n, OBJPROP_ANCHOR, s == 0 ? ANCHOR_TOP : ANCHOR_BOTTOM);
         ObjectSetInteger(0, n, OBJPROP_COLOR, s == 0 ? InpLqUnten : InpLqOben);
         ObjectSetString(0, n, OBJPROP_TOOLTIP, s == 0 ? "Long-Liquidation (geschätzt)" : "Short-Liquidation (geschätzt)");
         Fest(n);
        }
  }

//+------------------------------------------------------------------+
//| Zeichnen: Tabellen                                               |
//+------------------------------------------------------------------+
struct SZelle { string t; color fg, bg; bool fett; };
class CTafel
  {
public:
   int               id, sp, ze, w, h, kx, ky, kg, rh;       // kx, ky, kg: Knopf zum Minimieren
   SZelle            z[];
   bool              quer[];                             // Zeile geht über die ganze Breite
   void              Neu(const int nr, const int spalten) { id = nr; sp = spalten; ze = 0; ArrayResize(z, 0); ArrayResize(quer, 0); }
   void              Zeile(const bool ueberAlles = false)
     {
      ze++;
      ArrayResize(z, ze * sp);
      ArrayResize(quer, ze);
      quer[ze - 1] = ueberAlles;
      for(int s = 0; s < sp; s++)
         Setz(s, "", clrWhite, C'22,25,35');
     }
   void              Setz(const int s, const string t, const color fg, const color bg, const bool fett = false)
     {
      const int i = (ze - 1) * sp + s;
      z[i].t = t; z[i].fg = fg; z[i].bg = bg; z[i].fett = fett;
     }
   void              Zeig(const string titel, const int font, const bool klein);
   void              Platz(const ENUM_TA_POS pos, int &belegt[]);
  };

void CTafel::Zeig(const string titel, const int font, const bool klein)
  {
   const int size = -10 * MathMax(6, font), n = klein ? 0 : ze;
   int cw[];
   ArrayResize(cw, sp);
   ArrayInitialize(cw, 0);
   uint tw = 0, th = 0;
   TextSetFont(SCHRIFT, size, FW_BOLD);
   TextGetSize("Äg", tw, th);
   rh = (int)th + 4;
   const int pad = MathMax(4, (int)th / 3);
   int ganz = 0;
   for(int y = 0; y < n; y++)
      for(int s = 0; s < sp; s++)
        {
         if(z[y * sp + s].t == "")
            continue;
         uint a = 0, b = 0;
         TextGetSize(z[y * sp + s].t, a, b);
         if(quer[y])
            ganz = MathMax(ganz, (int)a + 2 * pad);
         else
            cw[s] = MathMax(cw[s], (int)a + 2 * pad);
        }
   TextGetSize(titel, tw, th);
   ganz = MathMax(ganz, (int)tw + 3 * pad + (id == 4 ? 1 : 2) * rh);
   int sum = 0;
   for(int s = 0; s < sp; s++)
      sum += cw[s];
   for(int s = 0; sum < ganz && n > 0; s = (s + 1) % sp) { cw[s]++; sum++; }
   w = MathMax(sum, ganz) + 2;
   h = rh * (n + 1) + 2;
   uint px[];
   ArrayResize(px, w * h);
   const uint rand = Argb(C'70,76,96'), kopf = Argb(C'38,42,58');
   ArrayInitialize(px, rand);
   for(int y = 1; y <= rh; y++)
      for(int x = 1; x < w - 1; x++)
         px[y * w + x] = kopf;
   for(int y = 0; y < n; y++)
     {
      int x0 = 1;
      for(int s = 0; s < sp; s++)
        {
         const uint c = Argb(quer[y] ? z[y * sp].bg : z[y * sp + s].bg);
         for(int yy = 1 + rh * (y + 1); yy < rh * (y + 2); yy++)
            for(int x = x0; x < x0 + cw[s]; x++)
               px[yy * w + x] = c;
         x0 += cw[s];
        }
     }
//--- Knopf
   kg = rh - 6;
   kx = w - 1 - kg - 4;
   ky = 4;
   for(int y = 0; y < kg; y++)
      for(int x = 0; x < kg; x++)
        {
         const bool rnd = (x == 0 || y == 0 || x == kg - 1 || y == kg - 1);
         const bool sym = klein ? ((x == 3 || x == kg - 4 || y == 3 || y == kg - 4) && x >= 3 && y >= 3 && x <= kg - 4 && y <= kg - 4) : (y == kg / 2 && x >= 3 && x <= kg - 4);
         px[(ky + y) * w + kx + x] = (rnd || sym) ? Argb(C'190,195,210') : kopf;
        }
   if(id != 4)                                           // Auge zum Ausblenden, links neben dem Minimieren-Knopf
     {
      const int ax = kx - kg - 5;
      for(int y = 0; y < kg; y++)
         for(int x = 0; x < kg; x++)
           {
            const double u = (x + 0.5 - kg / 2.0) / (kg / 2.0), t = (y + 0.5 - kg / 2.0) / (kg / 2.0), rand = 0.62 * (1 - u * u);
            const bool lid = MathAbs(MathAbs(t) - rand) < 1.3 / (kg / 2.0) * 0.75, pup = u * u + t * t < 0.085;
            if((lid && MathAbs(t) < 0.75) || pup)
               px[(ky + y) * w + ax + x] = Argb(C'190,195,210');
           }
     }
   TextOut(titel, pad, 1 + rh / 2, TA_LEFT | TA_VCENTER, px, w, h, Argb(clrWhite), COLOR_FORMAT_ARGB_NORMALIZE);
   for(int fett = 0; fett < 2; fett++)
     {
      TextSetFont(SCHRIFT, size, fett == 1 ? FW_BOLD : FW_NORMAL);
      for(int y = 0; y < n; y++)
        {
         int x0 = 1;
         for(int s = 0; s < sp; s++)
           {
            const SZelle c = z[y * sp + s];
            if(c.t != "" && c.fett == (fett == 1))
               TextOut(c.t, quer[y] ? w / 2 : x0 + cw[s] / 2, 1 + rh * (y + 1) + rh / 2, TA_CENTER | TA_VCENTER, px, w, h, Argb(c.fg), COLOR_FORMAT_ARGB_NORMALIZE);
            x0 += cw[s];
           }
        }
     }
   const string res = ResName("T" + IntegerToString(id)), o = g_pre + "T" + IntegerToString(id);
   if(!Res(res, px, w, h))
      return;
   if(ObjectFind(0, o) < 0)
     {
      ObjectCreate(0, o, OBJ_BITMAP_LABEL, 0, 0, 0);
      ObjectSetInteger(0, o, OBJPROP_ZORDER, 10);
      ObjectSetString(0, o, OBJPROP_TOOLTIP, "\n");
      Fest(o);
     }
   ObjectSetString(0, o, OBJPROP_BMPFILE, res);
  }

void CTafel::Platz(const ENUM_TA_POS pos, int &belegt[])
  {
   const string o = g_pre + "T" + IntegerToString(id);
   const int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS), ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS), spalte = (int)pos % 3;
   ObjectSetInteger(0, o, OBJPROP_XDISTANCE, spalte == 0 ? 8 : spalte == 1 ? (cw - w) / 2 : cw - w - 8);
   ObjectSetInteger(0, o, OBJPROP_YDISTANCE, pos >= POS_UL ? ch - h - 8 - belegt[pos] : 24 + belegt[pos]);
   belegt[pos] += h + 6;
  }

CTafel g_t1, g_t2, g_t3, g_t4;                           // TA, Backtest, Methoden, Leiste "einblenden"

// längste Serie von Gewinnen (was = 1) oder Verlusten (was = 0) aus den letzten InpSerie Trades
int Serie(const SFolge &f, const int was)
  {
   const int n = ArraySize(f.e);
   int lauf = 0, best = 0;
   for(int i = (InpSerie > 0 ? MathMax(0, n - InpSerie) : 0); i < n; i++)
     {
      lauf = (f.e[i] == was) ? lauf + 1 : 0;
      best = MathMax(best, lauf);
     }
   return(best);
  }
string JetztSerie(const SFolge &f)
  {
   const int n = ArraySize(f.e);
   if(n == 0)
      return("–");
   int z = 0;
   while(z < n && f.e[n - 1 - z] == f.e[n - 1])
      z++;
   return(IntegerToString(z) + (f.e[n - 1] == 1 ? (z == 1 ? " Gewinn" : " Gewinne") : (z == 1 ? " Verlust" : " Verluste")));
  }

const color T_BG = C'22,25,35', T_KOPF = C'34,37,48', T_WS = C'215,218,228', T_GRAU = C'165,170,185', T_GUT = C'60,200,130', T_SCHL = C'255,95,105';

void BtTafel()
  {
   if(!InpBtShow || ArraySize(g_stat) == 0)
      return;
   g_t2.Neu(2, 8);
   g_t2.Zeile();
   const string k[8] = {"RR", "Trades", "Treffer", "nötig", "Summe", "nach Kosten", "Serie +", "Serie –"};
   for(int s = 0; s < 8; s++)
      g_t2.Setz(s, k[s], T_GRAU, T_KOPF, true);
   for(int i = 1; i < ArraySize(g_stat); i++)
     {
      const SStat t = g_stat[i];
      const color b = (MathAbs(g_rr[i] - InpRR) < 1e-9) ? C'48,46,30' : T_BG;
      const double q = (t.n > 0) ? 100.0 * t.win / t.n : 0, soll = 100.0 / (1 + g_rr[i]);
      g_t2.Zeile();
      g_t2.Setz(0, StringFormat("1:%.4g", g_rr[i]), T_WS, b, true);
      g_t2.Setz(1, IntegerToString(t.n), T_WS, b);
      g_t2.Setz(2, t.n > 0 ? StringFormat("%.1f%%", q) : "–", q >= soll ? T_GUT : T_SCHL, b);
      g_t2.Setz(3, StringFormat("%.1f%%", soll), T_GRAU, b);
      g_t2.Setz(4, StringFormat("%+.0f R", t.brutto), t.brutto >= 0 ? T_GUT : T_SCHL, b);
      g_t2.Setz(5, StringFormat("%+.0f R", t.netto), t.netto >= 0 ? T_GUT : T_SCHL, b, true);
      g_t2.Setz(6, IntegerToString(Serie(g_fo[i], 1)), T_GUT, b);
      g_t2.Setz(7, IntegerToString(Serie(g_fo[i], 0)), T_SCHL, b);
     }
   g_t2.Zeile(true);
   const int n = ArraySize(g_tr);
   string akt = "Kein Signal";
   if(g_warten)
      akt = "Verlauf der höheren Zeitebenen wird geladen ...";
   else
      if(n > 0)
         akt = "Letztes Signal: " + SigText(g_tr[n - 1]) + (g_tr[n - 1].exitBar < 0 ? ", offen" : g_tr[n - 1].res > 0 ? ", Ziel erreicht" : ", Stop erreicht");
   g_t2.Setz(0, akt, T_WS, T_KOPF);
   g_t2.Zeile(true);
   g_t2.Setz(0, StringFormat("Aktuelle Serie bei 1:%.4g: ", InpRR) + JetztSerie(g_fo[0]), T_WS, T_KOPF);
   g_t2.Zeile(true);
   g_t2.Setz(0, (InpSerie > 0 ? "Serien aus den letzten " + IntegerToString(InpSerie) + " Trades" : "Serien aus allen Trades") + "  ·  seit " + TimeToString(g_ta.r[VORLAUF].time, TIME_DATE), C'140,145,160', T_KOPF);
   g_t2.Zeig("Backtest  ·  " + g_mName[g_me], InpBtFont, (g_klein & 2) != 0);
  }

void MvTafel()
  {
   if(!InpMvShow)
      return;
   g_t3.Neu(3, 6);
   g_t3.Zeile();
   const string k[6] = {"Methode", "Trades", "Treffer", "nach Kosten", "je Trade", "Serie –"};
   for(int s = 0; s < 6; s++)
      g_t3.Setz(s, k[s], T_GRAU, T_KOPF, true);
   const double soll = 100.0 / (1 + InpRR);
   for(int m = 0; m < ANZ_ME; m++)
     {
      const SStat t = g_mst[m];
      const color b = (m == g_me) ? C'28,58,92' : T_BG;
      const double q = (t.n > 0) ? 100.0 * t.win / t.n : 0;
      g_t3.Zeile();
      g_t3.Setz(0, g_mName[m], m == g_me ? clrWhite : T_WS, b, m == g_me);
      g_t3.Setz(1, IntegerToString(t.n), t.n < 100 ? C'235,180,90' : T_WS, b);
      g_t3.Setz(2, t.n > 0 ? StringFormat("%.1f%%", q) : "–", q >= soll ? T_GUT : T_SCHL, b);
      g_t3.Setz(3, StringFormat("%+.0f R", t.netto), t.netto >= 0 ? T_GUT : T_SCHL, b, true);
      g_t3.Setz(4, t.n > 0 ? StringFormat("%+.2f R", t.netto / t.n) : "–", t.netto >= 0 ? T_GUT : T_SCHL, b);
      g_t3.Setz(5, IntegerToString(Serie(g_mfo[m], 0)), T_SCHL, b);
     }
   g_t3.Zeile(true);
   g_t3.Setz(0, InpKlick ? "Klick auf eine Zeile wählt die Methode  ·  orange: unter 100 Trades" : "Orange: unter 100 Trades, wenig aussagekräftig", C'140,145,160', T_KOPF);
   g_t3.Zeile(true);
   string q = g_lq.oi ? "Liquidation: aus Open Interest, Stand " + TimeToString((datetime)g_lq.oiEnde, TIME_DATE | TIME_MINUTES) + " UTC" :
              g_lq.fehlt ? "Liquidation: Datei mit Open Interest fehlt, rechnet mit Tick-Volumen" : "Liquidation: geschätzt aus Tick-Volumen";
   const bool alt = g_lq.oi && !MQLInfoInteger(MQL_TESTER) && TimeGMT() - g_lq.oiEnde > 3 * 3600;
   if(alt)
      q += " (veraltet)";
   g_t3.Setz(0, q, alt || g_lq.fehlt ? C'235,180,90' : C'140,145,160', T_KOPF);
   g_t3.Zeig(StringFormat("Methoden-Vergleich  ·  1:%.4g", InpRR), InpBtFont, (g_klein & 4) != 0);
  }

void TaTafel()
  {
   if(!InpTaShow)
      return;
   int v[6], s = 0;
   ZeroMemory(v);
   bool da = true;
   string name = "";
   if(g_eigen)
     {
      da = g_tab.Load(1500, 0) && g_tab.n > VORLAUF;
      if(da)
        {
         g_tab.Calc(g_tab.n - 1);
         v[0] = g_tab.cS; v[1] = g_tab.cB; v[2] = g_tab.aS; v[3] = g_tab.aB; v[4] = g_tab.bS; v[5] = g_tab.bB;
         s = g_tab.st[g_tab.n - 1];
        }
      name = g_tab.sym + " " + TfName(g_tab.tf);
     }
   else
     {
      v[0] = g_ta.cS; v[1] = g_ta.cB; v[2] = g_ta.aS; v[3] = g_ta.aB; v[4] = g_ta.bS; v[5] = g_ta.bB;
      s = g_ta.st[g_ta.n - 1];
      name = _Symbol + " " + TfName(_Period);
     }
   string merk = StringFormat("%d%d|%d|%d|%d|%d|%d|%d|%d", da, g_klein, v[0], v[1], v[2], v[3], v[4], v[5], s);
   int ls[8];
   for(int i = 0; i < g_listeN; i++)
     {
      ls[i] = (g_liste[i].Load(1500, 0) && g_liste[i].n > VORLAUF) ? g_liste[i].st[g_liste[i].n - 1] : 9;
      merk += "|" + IntegerToString(ls[i]);
     }
   if(merk == g_taAlt)
      return;
   g_taAlt = merk;
   const color dk = C'16,18,26', hl = C'34,37,48', rot = C'255,90,90', gruen = C'80,200,100', grau = C'150,155,170', ws = clrWhite;
   const int S = v[0] + v[2] + v[4], B = v[1] + v[3] + v[5];
   g_t1.Neu(1, 13);
   g_t1.Zeile(true);
   g_t1.Setz(0, da ? ZustandText(s) : "keine Daten", ws, ZustandFarbe(s), true);
   const string kopf[4] = {"Pivots", "Oszillatoren", "Durchschnitte", "Summe"};
   const int spa[4] = {0, 3, 7, 10}, ges[4] = {4, 11, 17, 32};
   const string ps = StringFormat("%.1f%%", S / 0.32), pb = StringFormat("%.1f%%", B / 0.32), pn = StringFormat("%.1f%%", (32 - S - B) / 0.32);
   const color cr = C'190,60,60', cg = C'56,130,60', cn = C'20,105,115';
   for(int z = 0; z < 3; z++)
     {
      g_t1.Zeile();
      for(int g = 0; g < 4; g++)
        {
         const int a = (g < 3) ? v[2 * g] : S, b = (g < 3) ? v[2 * g + 1] : B;
         const color bg = (g % 2 == 0) ? dk : hl;
         g_t1.Setz(spa[g],     z == 0 ? "" : z == 1 ? IntegerToString(a) : "Sell", rot, bg);
         g_t1.Setz(spa[g] + 1, z == 0 ? kopf[g] : z == 1 ? IntegerToString(ges[g] - a - b) : "Neutral", z == 0 ? ws : grau, bg, z == 0);
         g_t1.Setz(spa[g] + 2, z == 0 ? "" : z == 1 ? IntegerToString(b) : "Buy", gruen, bg);
        }
      const bool sv = (S > B);
      g_t1.Setz(6, z == 0 ? (sv ? ps : pb) : z == 1 ? pn : (sv ? pb : ps), ws, z == 1 ? cn : (z == 0) == sv ? cr : cg, true);
     }
   if(g_listeN > 0)
     {
      string zeile = "";
      for(int i = 0; i < g_listeN; i++)
         zeile += (i > 0 ? "   ·   " : "") + TfName(g_liste[i].tf) + " " + (ls[i] == 9 ? "–" : ZustandText(ls[i]));
      g_t1.Zeile(true);
      int ho = 0, ru = 0;
      for(int i = 0; i < g_listeN; i++)
         if(ls[i] != 9) { if(ls[i] > 0) ho++; if(ls[i] < 0) ru++; }
      g_t1.Setz(0, zeile, ws, ho == g_listeN ? cg : ru == g_listeN ? cr : hl);
     }
   g_t1.Zeig(g_kurz + "  ·  " + name + ((g_klein & 1) != 0 ? "  ·  " + ZustandText(s) : ""), InpTaFont, (g_klein & 1) != 0);
   Ordnen();
  }

//+------------------------------------------------------------------+
//| Zeichnen: Kerzen-Countdown an der Bid-Linie                      |
//+------------------------------------------------------------------+
long Rest(const ENUM_TIMEFRAMES tf)
  {
   const long ps = PeriodSeconds(tf), jetzt = (long)TimeTradeServer();
   const long t0 = (long)iTime(_Symbol, tf, 0);
   if(tf == PERIOD_MN1)
     {
      MqlDateTime d;
      TimeToStruct((datetime)jetzt, d);
      d.day = 1; d.hour = d.min = d.sec = 0;
      if(++d.mon > 12) { d.mon = 1; d.year++; }
      return((long)StructToTime(d) - jetzt);
     }
   if(t0 > 0 && t0 + ps > jetzt && jetzt >= t0)
      return(t0 + ps - jetzt);
   if(tf == PERIOD_W1 && t0 > 0)
      return(ps - MathAbs(jetzt - t0) % ps);
   return(ps - jetzt % ps);                              // Pause im Handel: weiter nach der Uhr
  }
string RestText(const long s)
  {
   if(s >= 86400) return(StringFormat("%dT %02d:%02d:%02d", (int)(s / 86400), (int)(s % 86400 / 3600), (int)(s % 3600 / 60), (int)(s % 60)));
   if(s >= 3600)  return(StringFormat("%02d:%02d:%02d", (int)(s / 3600), (int)(s % 3600 / 60), (int)(s % 60)));
   return(StringFormat("%02d:%02d", (int)(s / 60), (int)(s % 60)));
  }

void Countdown()
  {
   const string o = g_pre + "U";
   int x = 0, y = 0, x2 = 0, y2 = 0;
   if(!InpCdShow || g_ta.n < 1 || !ChartTimePriceToXY(0, 0, g_ta.r[g_ta.n - 1].time, g_ta.r[g_ta.n - 1].close, x, y))
     {
      ObjectDelete(0, o);
      return;
     }
//--- höhere Zeitebenen oben, tiefere unten, der Chart liegt auf der Bid-Linie
   ENUM_TIMEFRAMES tf[];
   string l[];
   ArrayResize(tf, 1);
   tf[0] = _Period;
   const int m = StringSplit(InpCdListe, ',', l);
   for(int i = 0; i < m && ArraySize(tf) < 9; i++)
     {
      const ENUM_TIMEFRAMES t = TfVon(l[i]);
      bool schon = (t == PERIOD_CURRENT);
      for(int j = 0; j < ArraySize(tf); j++)
         schon = schon || tf[j] == t;
      if(schon)
         continue;
      int p = ArraySize(tf);
      ArrayResize(tf, p + 1);
      for(; p > 0 && PeriodSeconds(tf[p - 1]) < PeriodSeconds(t); p--)
         tf[p] = tf[p - 1];
      tf[p] = t;
     }
   const int n = ArraySize(tf);
   string a[], b[];
   color  c[];
   ArrayResize(a, n);
   ArrayResize(b, n);
   ArrayResize(c, n);
   int w1 = 0, w2 = 0, akt = 0;
   uint tw = 0, th = 0;
   TextSetFont("Arial", -10 * MathMax(6, InpCdFont), FW_BOLD);
   for(int i = 0; i < n; i++)
     {
      const long s = Rest(tf[i]), alt = PeriodSeconds(tf[i]) - s;
      if(tf[i] == _Period)
         akt = i;
      a[i] = (tf[i] == _Period ? "<--- " : "") + TfName(tf[i]);
      b[i] = " - " + RestText(s);
      c[i] = (InpCdOrange > 0 && s <= InpCdOrange) ? clrOrange : (InpCdRot > 0 && s <= InpCdRot) ? clrRed : (InpCdGruen > 0 && alt < InpCdGruen) ? clrLime :
             tf[i] == _Period ? clrWhite : clrSilver;
      TextGetSize(a[i], tw, th);
      w1 = MathMax(w1, (int)tw);
      TextGetSize(b[i], tw, th);
      w2 = MathMax(w2, (int)tw);
     }
   const int rh = (int)th + 4, w = w1 + w2 + 16, h = n * (rh + 2) + 4;
   uint px[];
   ArrayResize(px, w * h);
   ArrayInitialize(px, Argb(C'20,20,20'));
   for(int yy = 0; yy < h; yy++)
      for(int xx = 0; xx < w; xx++)
         if(yy == 0 || xx == 0 || yy == h - 1 || xx == w - 1)
            px[yy * w + xx] = Argb(clrSilver);
   for(int i = 0; i < n; i++)
     {
      const int o1 = 3 + i * (rh + 2), u1 = o1 + rh - 1;
      const uint rc = Argb(i == akt ? clrGold : clrDimGray);
      for(int xx = 3; xx < w - 3; xx++) { px[o1 * w + xx] = rc; px[u1 * w + xx] = rc; }
      for(int yy = o1; yy <= u1; yy++)  { px[yy * w + 3] = rc; px[yy * w + w - 4] = rc; }
      const uint fa = Argb(i == akt ? clrWhite : clrSilver);
      TextOut(a[i], 8 + w1, o1 + rh / 2, TA_RIGHT | TA_VCENTER, px, w, h, fa, COLOR_FORMAT_ARGB_NORMALIZE);
      TextOut(b[i], 8 + w1, o1 + rh / 2, TA_LEFT | TA_VCENTER, px, w, h, Argb(c[i]), COLOR_FORMAT_ARGB_NORMALIZE);
     }
//--- rechts neben einer offenen Box bleiben
   int links = x + InpCdX;
   const int t = ArraySize(g_tr) - 1;
   if(InpBoxShow && t >= 0 && g_tr[t].exitBar < 0 && InpBoxArt != BOX_LABELS && ChartTimePriceToXY(0, 0, Zeit(g_ta.n - 1 + MathMax(1, InpBoxAkt)), g_tr[t].entry, x2, y2))
     {
      links = MathMax(links, x2 + 8);
      int xa = 0;                                         // schmale Box: die Preise in der Mitte ragen heraus
      if(InpBoxText != BTX_RECHTS && InpBoxText != BTX_AUS && ChartTimePriceToXY(0, 0, g_ta.r[g_tr[t].bar].time, g_tr[t].entry, xa, y2))
         links = MathMax(links, (xa + x2) / 2 + 64);
      if(InpBoxText == BTX_RECHTS)
         links = MathMax(links, x2 + 110);
     }
   if(!Res(ResName("U"), px, w, h))
      return;
   if(ObjectFind(0, o) < 0)
     {
      ObjectCreate(0, o, OBJ_BITMAP_LABEL, 0, 0, 0);
      ObjectSetString(0, o, OBJPROP_TOOLTIP, "\n");
      Fest(o);
     }
   ObjectSetString(0, o, OBJPROP_BMPFILE, ResName("U"));
   ObjectSetInteger(0, o, OBJPROP_XDISTANCE, links);
   ObjectSetInteger(0, o, OBJPROP_YDISTANCE, y - (3 + akt * (rh + 2) + rh / 2));
  }

//+------------------------------------------------------------------+
//| Zeichnen: Ablauf                                                 |
//+------------------------------------------------------------------+
void Ordnen()                                            // Tabellen in derselben Ecke stapeln
  {
   int y[6];
   ArrayInitialize(y, 0);
   if((g_klein & 8) != 0)
     {
      g_t4.Platz(InpBtPos, y);
      return;
     }
   if(InpBtShow) g_t2.Platz(InpBtPos, y);
   if(InpMvShow) g_t3.Platz(InpMvPos, y);
   if(InpTaShow) g_t1.Platz(InpTaPos, y);
  }

void Zeichnen()
  {
   g_neu = false;
   ObjectsDeleteAll(0, g_pre + "T");                     // Tabellen und Countdown müssen über den Boxen liegen
   ObjectDelete(0, g_pre + "U");
   g_taAlt = "";
   if((g_klein & 8) != 0)
     {
      ObjectsDeleteAll(0, g_pre);
      g_t4.Neu(4, 1);
      g_t4.Zeig(g_kurz + "  ·  einblenden", InpBtFont, true);
      Ordnen();
      ChartRedraw();
      return;
     }
   LevelZeichnen();
   Boxen();
   Countdown();
   TaTafel();
   BtTafel();
   MvTafel();
   Ordnen();
   ChartRedraw();
  }

void OnTimer()
  {
   if(g_warten && g_ta.n > 0 && HoehereLaden())
     {
      g_warten = false;
      Nachholen();
      if(g_draw)
         Zeichnen();
     }
   if(!g_draw || g_done < 0 || (g_klein & 8) != 0)
      return;
   Countdown();
   TaTafel();
   ChartRedraw();
  }

void Merken()
  {
   GlobalVariableSet(Gv("Fenster"), g_klein);
   GlobalVariableSet(Gv("Methode"), g_me);
   GlobalVariableSet(Gv("Eingabe"), (int)InpMethode);
  }

void KlickTafel(const int nr, const int x, const int y)
  {
   if(nr == 4)
     {
      g_klein &= ~8;
      Merken();
      Zeichnen();
      return;
     }
   const int kx = (nr == 1) ? g_t1.kx : (nr == 2) ? g_t2.kx : g_t3.kx, kg = (nr == 1) ? g_t1.kg : (nr == 2) ? g_t2.kg : g_t3.kg;
   const int bit = (nr == 3) ? 4 : nr;
   if(y <= kg + 7 && x >= kx - kg - 7 && x < kx - 2)     // Auge: alles ausblenden
      g_klein |= 8;
   else
      if((g_klein & bit) != 0 || (y <= kg + 7 && x >= kx - 2))
         g_klein ^= bit;
      else
        {
         const int z = (nr == 3 && g_t3.rh > 0) ? (y - 1) / g_t3.rh - 2 : -1;
         if(nr != 3 || !InpKlick || g_warten || z < 0 || z >= ANZ_ME || z == g_me)
            return;
         g_me = z;
         Nachholen();
        }
   Merken();
   Zeichnen();
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(!g_draw || g_done < 0)
      return;
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      static color alt = clrNONE;
      if(alt != Grund())
        {
         alt = Grund();
         Zeichnen();
         return;
        }
      Ordnen();
      if((g_klein & 8) == 0)
         Countdown();
      ChartRedraw();
     }
   if(id != CHARTEVENT_OBJECT_CLICK || StringFind(sparam, g_pre) != 0)
      return;
   const int v = StringLen(g_pre);
   const ushort art = StringGetCharacter(sparam, v);
   if(art == 'T')
      KlickTafel((int)StringToInteger(StringSubstr(sparam, v + 1)), (int)lparam - (int)ObjectGetInteger(0, sparam, OBJPROP_XDISTANCE), (int)dparam - (int)ObjectGetInteger(0, sparam, OBJPROP_YDISTANCE));
   if(art == 'P' && StringGetCharacter(sparam, StringLen(sparam) - 1) == 'L')
     {
      const int i = (int)StringToInteger(StringSubstr(sparam, v + 1, StringLen(sparam) - v - 2)), n = ArraySize(g_auf);
      if(i == ArraySize(g_tr) - 1)
         return;
      int j = 0;
      while(j < n && g_auf[j] != i)
         j++;
      if(j < n)
         ArrayRemove(g_auf, j, 1);
      else
        {
         ArrayResize(g_auf, n + 1);
         g_auf[n] = i;
        }
      Zeichnen();
     }
  }
//+------------------------------------------------------------------+
