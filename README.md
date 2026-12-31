# TA Helper – MetaTrader 5

32 technische Prüfungen stimmen ab und ergeben **STRONG SELL, SELL, NEUTRAL, BUY oder STRONG BUY**. Vorlage ist der TradingView-Indikator „Technical Analysis Consulting Table (TACT)“, auch „TA helper“ genannt, von despotak und SoftKill21. Signale, Positions-Boxen, Backtest-Tabelle, Kerzen-Countdown und der EA sind hier dazugekommen.

[![TA Helper V3](bilder/infokarte-ta-helper-v3.png)](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/tag/v3)

> Keine Anlageberatung. Alle Ergebnisse sind Rückrechnungen und sagen nichts über die Zukunft aus. Die Chart-Ausschnitte sind Beispiele.

## Welche Datei brauche ich?

| Datei | Wofür | Download |
|---|---|---|
| **TA Helper V3** | Indikator mit acht Methoden im Vergleich, neuen Boxen und Backtest bis 1:10 | [EX5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v3/TA-Helper-V3.ex5) · [Quellcode MQ5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v3/TA-Helper-V3.mq5) |
| **TA Helper EA V2** | handelt die Signale von V3 automatisch, Methode wählbar, **nur auf Demo-Konten** | [EX5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/ea-v2/TA-Helper-EA-V2.ex5) · [Quellcode MQ5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/ea-v2/TA-Helper-EA-V2.mq5) |
| **TA Helper OI-Dienst** | nur für die Liquidations-Methoden bei Bitcoin: hält das Open Interest aktuell | [EX5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v3/TA-Helper-OI-Dienst.ex5) · [Quellcode MQ5](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/download/v3/TA-Helper-OI-Dienst.mq5) |
| TA Helper V2 / V1 | ältere Indikatoren | [V2](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/tag/v2) · [V1](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/tag/v1) |
| TA Helper EA V1 | älterer EA für die Signale von V2 | [EA V1](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases/tag/ea-v1) |

Einrichten:

1. In MT5 auf **Datei → Dateiordner öffnen** klicken. Indikatoren kommen nach `MQL5\Indicators`, der EA nach `MQL5\Experts`, der Dienst nach `MQL5\Services`.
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
- Boxen, Tabellen und Alarme rechnen mit einem Trade gleichzeitig. Trifft eine Kerze Stop und Ziel, zählt das als Verlust.
- Sechs Darstellungen: nur die aktuelle Box mit Haken oder X an alten Signalen (voreingestellt), nur aktuell, schmale Boxen, Striche, nur BUY/SELL oder alle Boxen.
- Der Countdown steht neben der laufenden Kerze und wird kurz vor Kerzenschluss rot und orange.

## Neu in V3

![TA Helper V3 mit Methoden-Vergleich](bilder/tahelper-v3-boxen.png)

- **Methoden-Vergleich:** Eine Tabelle zeigt alle Methoden mit Trades, Treffern, Ergebnis und längster Verlustserie. Ein Klick auf eine Zeile wechselt die Methode.
- **Boxen:** Entry, SL und TP stehen als Schild mittig auf der Linie, auf Wunsch auch nur als Schrift oder rechts daneben. Bis zu zehn TP-Linien, abschaltbar.
- **Alte Signale:** Ein Klick auf BUY oder SELL öffnet die Box von damals, ein zweiter schließt sie.
- **Backtest-Tabelle:** bis zwölf RR-Stufen, voreingestellt bis 1:10, dazu die längste Gewinn- und Verlustserie der letzten 100 Trades.
- **Auge in der Titelzeile:** blendet den ganzen Indikator aus. Eine kleine Leiste holt ihn zurück.

| Methode | Wann gibt es ein Signal? |
|---|---|
| **V1** | jeder Wechsel auf STRONG |
| **V2** (voreingestellt) | wie V1, dazu höhere Zeitebene und Abstand zur EMA 20 |
| **Kaskade** | bis zu drei höhere Zeitebenen zeigen in dieselbe Richtung, bei 15 Minuten also 1h, 4h und Tag |
| **Kaskade in Reihe** | dazu müssen sie von oben nach unten nacheinander gedreht haben |
| **BOS + höhere TF** | Strukturbruch: Schluss über dem letzten Hoch oder unter dem letzten Tief, höhere Zeitebene stimmt zu |
| **TA + frischer BOS** | STRONG höchstens zehn Kerzen nach einem Strukturbruch, höhere Zeitebene stimmt zu |
| **Liquidation: Umkehr** | STRONG BUY, nachdem Long-Level geholt wurden, SELL umgekehrt |
| **Liquidation: Schwung** | STRONG BUY, nachdem Short-Level geholt wurden, SELL umgekehrt |
| **Eigene Einstellung** | alle Bausteine einzeln wählbar |

### Liquidations-Level

![Methode Liquidation mit Leveln](bilder/tahelper-v3-liquidation.png)

Orange über dem Kurs sind Shorts, lila darunter Longs, Punkte zeigen geholte Level. Die Level sind **geschätzt**, der Rechenweg ist ähnlich wie bei [VrilyaSS Liquidation Levels](https://github.com/VrilyaSSLuxion/VrilyaSS-Liquidation-Levels-TradingView): Neue Positionen werden mit Hebel 5x bis 100x angenommen.

- **Bitcoin:** Grundlage ist das stündliche Open Interest von Bybit. Der **OI-Dienst** lädt es: Datei nach `MQL5\Services` legen, unter **Extras → Optionen → Expert Advisors** WebRequest für `https://api.bybit.com` erlauben, dann im Navigator unter „Dienste“ hinzufügen. Beim ersten Start holt er zwei Jahre.
- **Andere Symbole oder ohne Dienst:** Grundlage ist das Tick-Volumen. Das ist nur ein grober Ersatz.
- Die Tabelle zeigt, welche Quelle gilt und ob sie veraltet ist.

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
- Die Methode ist wie im Indikator wählbar, auch im Strategietester (EA V2).
- Der Indikator steckt schon in der EX5-Datei. Wer den EA selbst kompiliert, legt vorher `TA-Helper-V3.ex5` nach `MQL5\Indicators` (für EA V1: `TA-Helper-V2.ex5`).

## Ehrliches Ergebnis

Ein verlässlicher Vorteil ist **nicht nachgewiesen**. V1 und V2, August 2022 bis Dezember 2026, Kurse von MT5, Stop 2 × ATR, Ziel 1:2, Ergebnis je Trade in R nach Spread, in Klammern die Anzahl der Trades:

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

### Methoden von V3

Gleicher Zeitraum, Stop 2 × ATR, Ziel 1:2, Ergebnis je Trade in R nach Spread: **bis Dezember 2024 / ab Januar 2025** (Trades). Ein Strich heißt: unter 30 Trades oder keine Daten.

| Methode | Gold 1h | Gold 4h | BTC 1h | BTC 4h |
|---|---|---|---|---|
| V1 | −0,12 / 0,00 (1133) | +0,05 / +0,30 (283) | +0,10 / +0,08 (1266) | +0,07 / +0,06 (380) |
| V2 | −0,11 / +0,20 (707) | 0,00 / +0,39 (151) | +0,03 / +0,02 (879) | +0,05 / +0,01 (195) |
| Kaskade (zwei höhere) | −0,06 / +0,13 (561) | – | +0,15 / +0,04 (670) | – |
| Kaskade in Reihe (zwei höhere) | −0,03 / +0,14 (393) | – | +0,07 / +0,06 (491) | – |
| BOS + höhere TF | −0,16 / +0,13 (527) | +0,14 / +0,50 (115) | +0,04 / +0,06 (677) | +0,12 / +0,23 (135) |
| TA + frischer BOS | −0,09 / +0,07 (701) | +0,02 / +0,21 (155) | +0,17 / +0,02 (939) | +0,26 / +0,11 (203) |
| Liquidation: Umkehr | – | – | +0,01 / +0,28 (497) | −0,03 / +0,01 (275) |
| Liquidation: Schwung | – | – | +0,10 / +0,10 (1005) | +0,06 / +0,05 (364) |

- **BOS + höhere TF auf 4h** hatte bei Gold und BTC zusammen die besten Werte und war in beiden Zeiträumen im Plus, mit 115 und 135 Trades aber auf schmaler Grundlage. V1 und TA + frischer BOS waren dort ebenfalls in beiden Zeiträumen im Plus, meist schwächer.
- **Liquidation: Umkehr** auf BTC 1h war erst ab 2025 gut.
- Auf 15 Minuten half keine Methode deutlich.
- Es wurden viele Varianten verglichen, da sieht immer etwas zufällig gut aus. Im echten Handel ist eher mit schwächeren Werten zu rechnen.

EA V2 im Strategietester (0,5 % Risiko je Trade, Testkonto 100.000 USD, ab Januar 2025, Modell „1 Minute OHLC“):

| Markt | Methode | Trades | Ergebnis | Profitfaktor | größter Rückgang |
|---|---|---|---|---|---|
| Gold 1h | V2 | 325 | +36,9 % | 1,32 | 7,1 % |
| Gold 4h | BOS + höhere TF | 45 | +14,6 % | 2,44 | 3,3 % |
| BTC 4h | BOS + höhere TF | 68 | +7,6 % | 1,37 | 4,7 % |
| BTC 1h | Liquidation: Umkehr | 215 | +16,3 % | 1,22 | 6,8 % |

Bei BTC hatte der Tester nur 42 % Datenqualität. Alle vier Läufe decken nur den neueren, günstigeren Zeitraum ab.

EA V1 im Strategietester (Werkseinstellung mit 0,5 % Risiko je Trade, Testkonto 100.000 USD, Daten von RoboForex ab Januar 2025 bis Oktober oder November 2026, Modell „1 Minute OHLC“):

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
int h=iCustom(_Symbol,_Period,"TA-Helper-V3",true);         // true = nur rechnen, nichts zeichnen
```

Ab Kerze 1 lesen. Alle Signale stehen im Puffer, auch solche während eines offenen Trades.

| Puffer | Inhalt |
|---|---|
| 0 / 1 | BUY / SELL (1 oder 0) |
| 2 | Zustand von −2 (STRONG SELL) bis 2 (STRONG BUY) |
| 3 / 4 | Stimmen für BUY / SELL |
| 5 / 6 | Stop-Loss zum Signal / ATR 14 |
| 7 / 8 / 9 | Pivots / Oszillatoren / Durchschnitte, jeweils BUY minus SELL |
| 10 / 11 | ab V2: Zustand der höheren Zeitebene (`EMPTY_VALUE` = Verlauf fehlt noch) / Signal ohne Filter |
| 12 / 13 | ab V3: Richtung des letzten Strukturbruchs / Liquidation im Zeitfenster (1 Longs, 2 Shorts, 3 beide) |

## Versionen

Jede Version ist ein eigener Commit mit Tag und eigenem [Release](https://github.com/VrilyaSSLuxion/TA-Helper-MT5/releases).

| Version | Datum | Inhalt |
|---|---|---|
| **V1** (`v1`) | 30.12.2026 | Abstimmung wie im Original, dazu Signale, Boxen, Backtest-Tabelle, Countdown, Alarme |
| **V2** (`v2`) | 30.12.2026 | Filter für höhere Zeitebene, Abstand und ADX, weitere Zeitebenen, TP1 bis TP3 |
| **EA V1** (`ea-v1`) | 30.12.2026 | handelt die Signale von V2, nur auf Demo-Konten |
| **V3** (`v3`) | 31.12.2026 | acht Methoden mit Vergleichstabelle, BOS, Kaskade, Liquidations-Level, neue Boxen, Backtest bis 1:10 mit Serien, Ausblenden per Klick, OI-Dienst |
| **EA V2** (`ea-v2`) | 31.12.2026 | handelt die Signale von V3, Methode wählbar |

Geprüft: Die Signale aller Methoden wurden in 17 Kombinationen auf Gold und BTC mit einer getrennten Nachrechnung in Python verglichen, dazu Backtest-Tabelle und Serien in Stichproben. Alles stimmte überein. Mit Methode V2 liefert V3 dieselben Signale wie V2. Die EAs liefen im Strategietester. Nicht geprüft: der direkte Vergleich mit dem Original in TradingView, die EAs mit Live-Kursen auf einem Demo-Konto, die Alarme und der Abruf des OI-Dienstes in MT5 (nur die Auswertung einer echten Bybit-Antwort).

## Herkunft und Lizenz

- Abstimmung und Tabelle: [Technical Analysis Consulting Table (TACT)](https://www.tradingview.com/script/3xCiAiNN/) von despotak, mit Code von SoftKill21. Alles andere gehört nicht zum Original.
- Lizenz: [Mozilla Public License 2.0](LICENSE), wie das Original.
- Verwandt: [VuManChu Cipher B](https://github.com/VrilyaSSLuxion/VuManChu-Cipher-B-MT5) · [SMC Lite](https://github.com/VrilyaSSLuxion/SMC-Lite-MT5)

Meine Webseite: [Trading Tools](https://vrilyassluxion.github.io/tools/?bereich=metatrader) · [Indikatoren](https://vrilyassluxion.github.io/indikatoren/)
