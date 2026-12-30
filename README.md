# TA Helper – MetaTrader 5

32 technische Prüfungen stimmen ab und ergeben **STRONG SELL, SELL, NEUTRAL, BUY oder STRONG BUY**. Vorlage ist der TradingView-Indikator „Technical Analysis Consulting Table (TACT)“, auch „TA helper“ genannt, von despotak und SoftKill21. Signale, Positions-Boxen, Backtest-Tabelle, Kerzen-Countdown und der EA sind hier dazugekommen.

[![TA Helper V2](bilder/infokarte-ta-helper-v2.png)](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/tag/v2)

> Keine Anlageberatung. Alle Ergebnisse sind Rückrechnungen und sagen nichts über die Zukunft aus. Die Chart-Ausschnitte sind Beispiele.

## Welche Datei brauche ich?

| Datei | Wofür | Download |
|---|---|---|
| **TA Helper V2** | Indikator mit Filtern, mehreren Zeitebenen und TP1 bis TP3 | [EX5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v2/TA-Helper-V2.ex5) · [Quellcode MQ5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v2/TA-Helper-V2.mq5) |
| **TA Helper V1** | Indikator, Abstimmung wie im Original, ohne Filter | [EX5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v1/TA-Helper-V1.ex5) · [Quellcode MQ5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v1/TA-Helper-V1.mq5) |
| **TA Helper EA V1** | handelt die Signale von V2 automatisch, **nur auf Demo-Konten** | [EX5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/ea-v1/TA-Helper-EA-V1.ex5) · [Quellcode MQ5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/ea-v1/TA-Helper-EA-V1.mq5) |

Einrichten:

1. In MT5 auf **Datei → Dateiordner öffnen** klicken. Indikatoren kommen nach `MQL5\Indicators`, der EA nach `MQL5\Experts`.
2. Im **Navigator** mit der rechten Maustaste auf „Indikatoren“ oder „Expert Advisors“ klicken und **Aktualisieren** wählen.
3. In den Chart ziehen. Alle Einstellungen stehen im Reiter „Eingaben“.

## Was wird geprüft?

| Gruppe | Stimmen |
|---|---|
| Oszillatoren (11) | RSI, Stochastik, CCI, ADX, Awesome Oscillator, Momentum, MACD, Stochastik-RSI, Williams %R, Bull Bear Power, Ultimate Oscillator |
| Durchschnitte (17) | EMA und SMA 5, 10, 20, 30, 50, 100, 200, Ichimoku-Basislinie, VWMA 20, Hull 9 |
| Pivots (4) | Traditional, Fibonacci, Woodie, Camarilla |

- **BUY** heißt: mehr als 16 von 32 Stimmen für BUY. **STRONG BUY** heißt: Zusätzlich müssen alle drei Gruppen in dieselbe Richtung zeigen. SELL gilt umgekehrt.
- Wie im Original zählt ein RSI über 70 als BUY und nicht als „überkauft“. Der TA Helper misst, wie stark ein Trend schon läuft, und meldet deshalb oft spät.
- Die Vorgabe `CRYPTOCAP:TOTAL` aus TradingView gibt es in MT5 nicht. Hier ist das Chart-Symbol voreingestellt, ein anderes Symbol und eine andere Zeitebene sind für die TA-Tabelle wählbar.
- MT5 liefert meist Tick-Volumen. Die Stimme der VWMA kann deshalb von TradingView abweichen.

## Signale und Boxen

![Gold, 1 Stunde](bilder/tahelper-v2-gold.png)

- Ein Signal kommt, wenn der Zustand auf STRONG BUY oder STRONG SELL wechselt, auf Wunsch auch bei BUY und SELL. Es steht bei **Kerzenschluss** fest und verschwindet nicht mehr.
- Einstieg zur Eröffnung der nächsten Kerze. Stop voreingestellt 2 × ATR 14, wählbar sind auch Swing und Signalkerze. Ziel voreingestellt 1:2.
- Boxen, Tabelle und Alarme rechnen mit einem Trade gleichzeitig. Trifft eine Kerze Stop und Ziel, zählt das als Verlust.
- Sechs Darstellungen: nur die aktuelle Box mit Haken oder X an alten Signalen (voreingestellt), nur aktuell, schmale Boxen, Striche, nur BUY/SELL oder alle Boxen.
- Beide Tabellen lassen sich mit dem Knopf rechts oben minimieren.
- Der Countdown steht neben der laufenden Kerze und wird kurz vor Kerzenschluss rot und orange.

## Neu in V2

| Filter | Was er tut | Voreinstellung |
|---|---|---|
| 1 Höhere Zeitebene | Dort muss die Abstimmung in dieselbe Richtung zeigen (15 min → 1h, 1h → 4h, 4h → Tag) | an |
| 2 Abstand | Der Kurs darf höchstens 1,5 × ATR von der EMA 20 weg sein | an |
| 3 ADX | Mindeststärke des Trends | aus |

Dazu eine Zeile mit fünf weiteren Zeitebenen und Linien für TP1 bis TP3. Mit beiden Filtern aus sind die Signale gleich wie in V1. Filter 1 braucht mindestens 300 Kerzen Verlauf auf der höheren Zeitebene.

## EA: nur für Demo-Konten

- Auf einem echten Konto handelt der EA nicht. Das ist fest eingebaut und keine Einstellung.
- Eine Position je Symbol und Magic, immer mit Stop und Ziel. Kein Nachkaufen, kein Martingale.
- Positionsgröße: 0,5 % Risiko je Trade (voreingestellt) oder feste Lotgröße. Wäre schon die kleinste Lotgröße mehr Risiko als eingestellt, lässt er den Trade aus.
- Schutz: Grenze für Spread und Tagesverlust, Handelszeiten, auf Wunsch Stop auf Einstieg.
- Knopf EIN/AUS im Chart. Er stoppt neue Trades, eine offene Position behält Stop und Ziel.
- Der Indikator V2 steckt schon in der EX5-Datei. Wer den EA selbst kompiliert, legt vorher `TA-Helper-V2.ex5` nach `MQL5\Indicators`.

## Ehrliches Ergebnis

Ein verlässlicher Vorteil ist **nicht nachgewiesen**. August 2022 bis Dezember 2026, Kurse von MT5, Stop 2 × ATR, Ziel 1:2, Ergebnis je Trade in R nach Spread, in Klammern die Anzahl der Trades:

| Markt | Version | Treffer | gesamt | bis Dezember 2024 | ab Januar 2025 | Zufallseinstieg |
|---|---|---|---|---|---|---|
| Gold 15 min | V1 | 33,3 % | −0,23 (3.818) | −0,38 | −0,06 | −0,23 |
| Gold 15 min | V2 | 33,2 % | −0,24 (2.593) | −0,41 | −0,06 | −0,23 |
| Gold 1h | V1 | 35,1 % | −0,06 (1.133) | −0,12 | 0,00 | −0,10 |
| Gold 1h | V2 | 39,1 % | +0,05 (696) | −0,10 | +0,20 | −0,10 |
| Gold 4h | V1 | 41,0 % | +0,16 (283) | +0,05 | +0,30 | −0,01 |
| Gold 4h | V2 | 42,5 % | +0,21 (134) | −0,03 | +0,39 | −0,01 |
| BTC 15 min | V1 | 33,9 % | +0,01 (5.157) | 0,00 | +0,02 | −0,01 |
| BTC 15 min | V2 | 33,2 % | −0,01 (3.537) | 0,00 | −0,02 | −0,01 |
| BTC 1h | V1 | 36,5 % | +0,09 (1.266) | +0,10 | +0,08 | −0,02 |
| BTC 1h | V2 | 34,0 % | +0,02 (873) | +0,01 | +0,02 | −0,02 |
| BTC 4h | V1 | 35,5 % | +0,06 (380) | +0,07 | +0,06 | +0,08 |
| BTC 4h | V2 | 34,6 % | +0,04 (185) | +0,07 | +0,01 | +0,08 |

Was man daraus lesen kann:

- **V2 ist nicht überall besser.** Bei Gold ab 1h haben die Filter geholfen, aber nur im neueren Zeitraum. Bei BTC war V1 auf allen drei Zeitebenen besser.
- Gold ist ab 2025 stark gestiegen, und der größte Teil des Gewinns kam aus Long-Trades. In einem anderen Markt kann das wegfallen.
- Auf 15 Minuten waren die Signale kaum besser als ein zufälliger Einstieg.
- Gebühren und Swap sind nicht enthalten.

EA im Strategietester (Werkseinstellung mit 0,5 % Risiko je Trade, Testkonto 100.000 USD, Daten von RoboForex ab Januar 2025 bis Oktober oder November 2026, Modell „1 Minute OHLC“):

| Markt | Trades | Ergebnis | Profitfaktor | größter Rückgang |
|---|---|---|---|---|
| Gold 1h | 304 | +33,9 % | 1,31 | 5,7 % |
| Gold 4h | 63 | +9,5 % | 1,56 | 3,4 % |
| BTC 1h | 363 | −10,7 % | 0,91 | 16,9 % |
| BTC 4h | 90 | +0,5 % | 1,02 | 7,2 % |

- Das ist nur der neuere Zeitraum, in dem Gold stark gestiegen ist. Bis 2024 war Gold in der Tabelle oben mit V2 im Minus.
- Bei BTC hatte der Tester nur 37 % Datenqualität.
- **Kleines Konto:** Mit 10.000 USD war auf Gold 4h oft schon 0,01 Lot mehr als 0,5 % Risiko. Der EA ließ diese Trades aus, von 63 blieben 22 übrig.

## Für eigene EAs

```mql5
int h=iCustom(_Symbol,_Period,"TA-Helper-V2",true);         // true = nur rechnen, nichts zeichnen
```

Ab Kerze 1 lesen. Alle Signale stehen im Puffer, auch solche während eines offenen Trades.

| Puffer | Inhalt |
|---|---|
| 0 / 1 | BUY / SELL (1 oder 0) |
| 2 | Zustand von −2 (STRONG SELL) bis 2 (STRONG BUY) |
| 3 / 4 | Stimmen für BUY / SELL |
| 5 / 6 | Stop-Loss zum Signal / ATR 14 |
| 7 / 8 / 9 | Pivots / Oszillatoren / Durchschnitte, jeweils BUY minus SELL |
| 10 / 11 | nur V2: Zustand der höheren Zeitebene (`EMPTY_VALUE` = Verlauf fehlt noch) / Signal ohne Filter |

## Versionen

Jede Version ist ein eigener Commit mit Tag und eigenem [Release](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases).

| Version | Datum | Inhalt |
|---|---|---|
| **V1** (`v1`) | 30.12.2026 | Abstimmung wie im Original, dazu Signale, Boxen, Backtest-Tabelle, Countdown, Alarme |
| **V2** (`v2`) | 30.12.2026 | Filter für höhere Zeitebene, Abstand und ADX, weitere Zeitebenen, TP1 bis TP3 |
| **EA V1** (`ea-v1`) | 30.12.2026 | handelt die Signale von V2, nur auf Demo-Konten |

Geprüft: Zustand, Signale, Stop und Filter wurden in sechs Einstellungen auf Gold und BTC mit einer getrennten Nachrechnung in Python verglichen, ebenso die Backtest-Tabelle für Gold 1h. Alles stimmte überein. Der EA lief im Strategietester. Nicht geprüft: der direkte Vergleich mit dem Original in TradingView, der EA mit Live-Kursen auf einem Demo-Konto sowie die Alarme.

## Herkunft und Lizenz

- Abstimmung und Tabelle: [Technical Analysis Consulting Table (TACT)](https://www.tradingview.com/script/3xCiAiNN/) von despotak, mit Code von SoftKill21. Alles andere gehört nicht zum Original.
- Lizenz: [Mozilla Public License 2.0](LICENSE), wie das Original.
- Verwandt: [VuManChu Cipher B](https://github.com/VrilyaSSLuxion/VuManChu-Cipher-B-MT5) · [SMC Lite](https://github.com/VrilyaSSLuxion/SMC-Lite-MT5)

Meine Webseite: [Trading Tools](https://vrilyassluxion.github.io/tools/?bereich=metatrader) · [Indikatoren](https://vrilyassluxion.github.io/indikatoren/)
