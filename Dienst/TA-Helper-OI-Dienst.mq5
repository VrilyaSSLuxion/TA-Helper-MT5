//+------------------------------------------------------------------+
//| TA-Helper-OI-Dienst.mq5 – hält das Open Interest von Bitcoin aktuell
//+------------------------------------------------------------------+
// Dienst (Navigator -> Dienste) für TA-Helper-V3. Holt stündlich das Open Interest von BTCUSDT bei Bybit (öffentlich, ohne Schlüssel)
// und schreibt es in den gemeinsamen Ordner von MetaTrader: Common\Files\TAH-OI-BTC.csv (Zeit UTC;Open Interest in BTC).
//
// EINMAL ERLAUBEN: Extras -> Optionen -> Expert Advisors -> "WebRequest für folgende URLs erlauben" -> https://api.bybit.com
// Ohne den Dienst rechnet TA-Helper-V3 die Liquidations-Level aus dem Tick-Volumen. Der Dienst handelt nicht.
//
// Lizenz: Mozilla Public License 2.0 (https://mozilla.org/MPL/2.0/)
//+------------------------------------------------------------------+
#property service
#property copyright "VrilyaSS"
#property link      "https://github.com/VrilyaSSLuxion/TA-Helper-MT5"
#property version   "1.00"
#property description "Lädt stündlich das Open Interest von Bitcoin (Bybit) für TA-Helper-V3"
input int InpTage = 730;       // Beim ersten Start so viele Tage laden

#define DATEI "TAH-OI-BTC.csv"

long Letzter()                                           // letzter Zeitpunkt in der Datei
  {
   const int f = FileOpen(DATEI, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE);
   if(f == INVALID_HANDLE)
      return(0);
   long t = 0;
   while(!FileIsEnding(f))
      t = MathMax(t, StringToInteger(FileReadString(f)));
   FileClose(f);
   return(t);
  }

// Holt höchstens 200 Stunden ab "von" und hängt sie an. Rückgabe: neuer letzter Zeitpunkt, -1 = Fehler
long Hole(const long von)
  {
   const long bis = MathMin(von + 199 * 3600, ((long)TimeGMT() / 3600) * 3600);
   const string url = StringFormat("https://api.bybit.com/v5/market/open-interest?category=linear&symbol=BTCUSDT&intervalTime=1h&limit=200&startTime=%I64d&endTime=%I64d", von * 1000, bis * 1000);
   char leer[], ant[];
   string kopf;
   ResetLastError();
   const int rc = WebRequest("GET", url, "", 10000, leer, ant, kopf);
   if(rc != 200)
     {
      if(GetLastError() == 4014 || rc == -1)
         Print("TA-Helper-OI-Dienst: Keine Antwort. Ist https://api.bybit.com unter Extras -> Optionen -> Expert Advisors erlaubt? Fehler ", GetLastError());
      else
         Print("TA-Helper-OI-Dienst: Bybit antwortet mit ", rc);
      return(-1);
     }
   const string s = CharArrayToString(ant, 0, WHOLE_ARRAY, CP_UTF8);
   long   t[];
   double q[];
   int n = 0, p = 0;
   while((p = StringFind(s, "\"openInterest\":\"", p)) >= 0)
     {
      p += 16;
      const double w = StringToDouble(StringSubstr(s, p, StringFind(s, "\"", p) - p));
      const int z = StringFind(s, "\"timestamp\":\"", p);
      if(z < 0)
         break;
      const long zeit = StringToInteger(StringSubstr(s, z + 13, 13)) / 1000;
      if(w > 0 && zeit >= von && zeit <= bis)
        {
         ArrayResize(t, n + 1, 200);
         ArrayResize(q, n + 1, 200);
         t[n] = zeit;
         q[n++] = w;
        }
     }
   if(n == 0)
      return(StringFind(s, "\"retCode\":0") >= 0 ? bis : -1);   // Lücke bei Bybit: weiter danach
   const int f = FileOpen(DATEI, FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ);
   if(f == INVALID_HANDLE)
      return(-1);
   FileSeek(f, 0, SEEK_END);
   for(int i = n - 1; i >= 0; i--)                       // Bybit liefert die neuesten zuerst
      FileWriteString(f, StringFormat("%I64d;%.3f\r\n", t[i], q[i]));
   FileClose(f);
   return(t[0]);
  }

void OnStart()
  {
   while(!IsStopped())
     {
      long t = Letzter();
      if(t == 0)
         t = ((long)TimeGMT() / 3600 - 24 * MathMax(30, InpTage)) * 3600;
      bool ok = true;
      while(!IsStopped() && ok && t + 3600 <= (long)TimeGMT())
        {
         const long neu = Hole(t + 3600);
         ok = (neu > t);
         t = neu;
         Sleep(200);
        }
      for(int i = 0; i < (ok ? 60 : 300) && !IsStopped(); i++)
         Sleep(1000);
     }
  }
//+------------------------------------------------------------------+
