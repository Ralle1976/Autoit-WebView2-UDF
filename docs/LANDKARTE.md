# Domänen-Landkarte — Autoit-WebView2-UDF

**Stand:** 2026-12-10 · **Zweig:** Blueprint der nächsten Welle (repo-eigene Zählung:
nach `wave-7`; der Fleet-Auftrag nennt dieselbe Etappe „Wave 5") · **Rahmen:**
`RAHMENPLAN.md` (Abschnitte 8–9) · **Spezifikation:** `SPEC_WALL.md` § 13 (Entwurf) ·
**Prüfungen:** `ACCEPTANCE_TESTS.md` Abschnitt J (geplant)

Die Landkarte erfasst jeden Kunden-Workflow der Bibliothek, seine Randfälle und die
Lücken gegen den Benchmark — lückenlos, auch was nicht sofort gebaut wird. Sie trennt
glasklar: **(A)** der Kernumfang der nächsten Welle, **(B)** vorbereitete
Erweiterungshaken, die ohne Umbau andocken. Der Ist-Stand ist unbestechlich gegen den
Code und die Gates geprüft, nicht gegen die Absichten.

## 1. Benchmark-Postur (Produktleitung)

Gemessen wird weiter an `IE.au3` und Playwright (`RAHMENPLAN.md` Abschnitt 2). Der
15-Minuten-Substitutionscheck gegen freie Alternativen:

| Weg | Deckt ab | Fehlt ihm |
|---|---|---|
| WebDriver-UDFs + chromedriver (freie AutoIt-UDFs) | warten, lesen, schreiben, klicken, Frames, Dialoge | externer Treiber-Prozess, externes Browser-Fenster, Treiber-Pflege; kein Einbetten |
| CDP-basierte Chrome-UDFs | weitreichend über das DevTools-Protokoll | externes Chrome-Fenster, Protokoll-Fluktuation; kein Einbetten |
| Playwright / Puppeteer | vollständig | Node-Laufzeit; kein AutoIt |
| **Diese UDF** | Warten/Lesen/Schreiben/Klicken, Dialoge, neue Fenster, zwei Navigationsebenen, Script-Pfad mit Warteschlange | Rahmenname, sichtbares Aufräumen, Pump in eigenen Schleifen |

Die Differenzierung bleibt: eingebettete WebView2 im eigenen GUI — kein externes
Browser-Fenster, kein Treiber-Prozess, Evergreen-Runtime, reines COM. Der reale
Nutzer-Fall aus Issue #1 (Werte, die sich alle rund 100 ms ändern, aus einer Seite, die
man nicht besitzt) ist der nächste Nutzwert, kein erfundener.

## 2. Nutzer-Workflows heute (vollständig)

| # | Workflow | Werkzeug | Stand |
|---|---|---|---|
| 1 | Instanz erzeugen, diagnostizieren, schließen | `_WebView2_Create`, Ordner- und Laufzeit-Prüfung, Zwei-Instanzen-Nachweis | abgeschlossen |
| 2 | Warten, lesen, schreiben, klicken (15-Minuten-Test) | `WebView2_Dom.au3` | abgeschlossen |
| 3 | Skript-Dialoge beantworten | `_WebView2_SetScriptDialogCallback` | abgeschlossen |
| 4 | Neue Fenster (`target="_blank"`) | `_WebView2_SetNewWindowPolicy` | abgeschlossen |
| 5 | Navigation des obersten Dokuments steuern | `_WebView2_SetNavigationPolicy` | abgeschlossen |
| 6 | Rahmen-Navigationen steuern | `_WebView2_SetFrameNavigationPolicy` | abgeschlossen; der Name des Rahmens fehlt (R1) |
| 7 | Script ausführen, Ergebnis empfangen | `_WebView2_ExecuteScript` / `…Async` über die Warteschlange | abgeschlossen; Pump und Aufräumen offen (R2, R3) |
| 8 | Kooperative Seite: WebMessage | WebMessage-Empfänger | abgeschlossen (Beispiel-Nachweis) |
| 9 | Screenshot | `_WebView2_Capture` | abgeschlossen |
| 10 | Fremde Seite auslesen, ohne dass sie mitwirkt | `_WebView2_InjectValuePoller` | abgeschlossen |

## 3. Randfälle, die der Kern heute trägt (gemessen)

Referenz: `SPEC_WALL.md` Abschnitt 8, 9.7, 11.7 und 12.7. In Kürze: eine verspätete
Antwort landet in der Zeile des Aufrufs, der aufgegeben hat, und verfälscht den nächsten
Aufruf nicht; ein 7 s blockiertes Dokument bricht ein 20 s-Warten nicht; ein einzelnes
Surrogat wird U+FFFD statt den Aufruf ins Leere laufen zu lassen; NUL fließt als
`\u0000`; Ergebnisse bis 16 777 216 Zeichen; ein feindseliger Selector erreicht die
Seite als JSON-String-Literal; eine abgebrochene Navigation meldet Fehler statt Erfolg;
Rahmen-Richtlinie und Dokument-Richtlinie sind zwei Werte; die Console bleibt still.

## 4. Ist-Stand-Prüfung (2026-12-10, unbestechlich)

- **Gates, erneut gemessen auf diesem Stand:** Hygiene 0 Findings, öffentlicher
  Safety-Scan 0 Probleme, Protokollcheck gegen SDK 1.0.3650.58 grün, 14 Selbsttests
  grün, Offline-Suite grün. Der Kern trägt.
- **Code gelesen, nicht geglaubt:** `_WV2SQ_Prune` räumt nur beantwortete und
  aufgegebene Zeilen ab — eine Zeile ohne Antwort bleibt für die Prozesslaufzeit (R2).
  Der Rahmen-Handler meldet das WebView2 als Absender des Ereignisses; der Name des
  Rahmens ist nicht Teil davon (R1). Die gemeinsame Entscheidung ruft den Rückruf mit
  genau drei Argumenten (R1-Vertragsfrage).
- **SDK 1.0.3650.58 aus dem Repository-Lieferstand (`bin/webview2.nupkg`) gelesen:**
  `ICoreWebView2Frame::get_Name`, `ICoreWebView2Frame2::add_NavigationStarting`,
  `ICoreWebView2_4::add_FrameCreated` existieren; eine Rahmen-Enumeration existiert
  **nicht** (0 Treffer) — die Rahmenliste kann nur über `FrameCreated` wachsen, und
  Rahmen, die vor der Registrierung bestanden, bleiben unerreichbar.
- **Proof-Bilder geprüft:** beide Wave-7-Bilder wurden gegen `DESIGN.md` befundet
  (Abschnitt 7 unten); der kontextlose Durchgang bleibt offen (R4).
- **Drift-Befund:** der Kopf der `docs/RELEASE_CHECKLIST.md` erzählt noch die Basis
  `main @ 3b606b7` (Navigation), die Tabellen tragen Wave 7 — in der Release-Welle zu
  korrigieren (R10).
- **Nummerierung:** Fleet zählt diese Etappe „Wave 5", das Repo zählt `wave-2` …
  `wave-7`; diese Etappe ist repo-eigen die **achste** Welle. Die Kollision ist
  dokumentiert, nicht still umbenannt.

## 5. Lücken-Audit

| Nr | Lücke | Prio | Klasse |
|---|---|---|---|
| R1 | Der Name eines Rahmens fehlt im Ereignis (`add_FrameNavigationStarting` übergibt den WebView2); ein Rückruf, der Rahmen unterscheiden muss, braucht `ICoreWebView2Frame2::add_NavigationStarting` und die Rahmenliste | P1 | **(A) V1** |
| R2 | Nie antwortende Script-Anfragen bleiben für die Prozesslaufzeit in der Warteschlange; die Zahl ist intern (`_WV2SQ_Pending`), das Aufräumen hängt am nächsten Aufruf | P1 | **(A) V1** |
| R3 | Ein öffentlicher „pumpe einmal"-Aufruf fehlt: der asynchrone Rückruf kommt nur, wenn jemand Nachrichten verteilt; ein Skript im eigenen Kreis bekommt ihn nie (realer Nutzer-Fall: Issue #1, offen seit 2026-10-07) | P1 | **(A) V1** |
| R4 | Die kontextlose Bildprüfung der beiden Wave-7-Nachweise: diese Stage hat beide Bilder gelesen und PASS befundet (nicht kontextlos); der frische Durchgang bleibt Aufgabe der Umsetzungs-Welle | P2 | (A) QA-Anteil |
| R5 | Geteilte Politiken je Prozess (letzte gewinnt für alle Instanzen) — dokumentiert, keine Instanz-Trennung | P2 | (B) Haken |
| R6 | Ursprungs-Bindung: Eingaben nur an ein Dokument mit erwarteter Adresse (heute Rezept in der Doku) | P2 | (B) Haken |
| R7 | `remove_*` wird nie gerufen: die gemeinsamen Ereignis-Handler leben für die Prozesslaufzeit | P3 | (B) Haken |
| R8 | Downloads, `PrintToPdf`, Cookies, Profile | P3 | (B) Haken |
| R9 | Repo-weite Statik-Prüfung, dass AutoIt-Array-Schleifen bei `UBound($a) - 1` stoppen (heute nur ein Modul bewacht) | P3 | (B) Haken |
| R10 | Kopf-Drift in `docs/RELEASE_CHECKLIST.md` (siehe Abschnitt 4) | P3 | Doku-Fix der Release-Welle |

## 6. (A) V1-Kernumfang der nächsten Welle

Konkret und testbar; die Verträge stehen im Entwurf in `SPEC_WALL.md` § 13, die
Prüfungen in `ACCEPTANCE_TESTS.md` Abschnitt J.

1. **Rahmenname** (R1): die Rahmen-Richtlinie wechselt die Ereignisquelle zu
   `ICoreWebView2_4::add_FrameCreated` plus `ICoreWebView2Frame2::add_NavigationStarting`
   je Rahmen; der Rückruf bekommt den Namen als viertes Argument. Rahmen, die vor dem
   ersten Richtlinien-Aufruf bestanden, bleiben ohne die Richtlinie (das SDK hat keine
   Rahmen-Enumeration); das Muster „Richtlinie vor der ersten Navigation rufen" steht in
   der Doku — wie bei den Skript-Dialogen. Für jedes Dokument, das nach dem Aufruf
   geladen wird, gilt die Richtlinie vollständig, Vorgabe `"deny"` inbegriffen.
2. **Warteschlange sichtbar und aufgeräumt** (R2): `_WebView2_ScriptQueuePending()`
   macht die offenen Zeilen öffentlich; `_WebView2_Pump()` räumt beantwortete
   aufgegebene Zeilen auch ohne einen neuen Aufruf ab. Die Freigabe nie antwortender
   Zeilen beim Schließen einer Instanz wird erst nach einer Sandbox-Messung gebaut
   (ruft die Runtime den Handler noch nach dem Schließen?); sonst bleibt es bei der
   Zählung und der Grenze in der Doku.
3. **Pump-once** (R3): `_WebView2_Pump()` verteilt die bereitliegenden Nachrichten des
   Threads einmal — ohne Schlaf, ohne Warteschleife — und liefert ihre Zahl; asynchrone
   Rückrufe kommen damit im eigenen Kreis des Aufrufers an. Das Rezept für Issue #1
   geht als Doku-Rezept in Wiki und Troubleshooting.

Kein Teil dieses Kerns ändert einen bestehenden Vertrag außer dem Rahmen-Rückruf (drei
zu vier Argumenten). v2.1.0 ist unveröffentlicht; der Wechsel geht laut: CHANGELOG,
Berichtigung von S-FNAV-3, Selbsttest, Rot-Beleg.

## 7. (B) Erweiterungshaken, ohne Umbau andockbar

| Haken | Andockstelle | Vorbereitung in dieser Welle |
|---|---|---|
| Rahmen-Zulassungsliste nach Name | die Rahmen-Tabelle trägt Name und Zeiger je Rahmen | Tabelle mit Namen von Anfang an; der Filter ist eine Erweiterung der gemeinsamen Entscheidung |
| Politiken je Instanz statt je Prozess | die Ereignis-Tabelle kennt je Instanz; die Politiken liegen in Modul-Globals | Haken dokumentiert; Umzug in eine Instanz-Tabelle ohne API-Änderung |
| Ursprungs-Bindung (R6) | Rezept in Doku; eine API käme als optionales Argument der Dom-Funktionen | Grenze bleibt benannt; keine vorzeitige API |
| Handler-Freigabe (R7) | die `remove_*`-Indizes sind über `check_protocol.py` validierbar | Grenze dokumentiert; Freigabe nur mit messbarem Nutzennachweis |
| Downloads/Print/Cookies/Profile (R8) | eigene Module unterhalb des Schirms, wie `WebView2_FrameNavigation.au3` und `WebView2_ScriptQueue.au3` es gezeigt haben | Schichtenplan bleibt maßgeblich (`RAHMENPLAN.md` Abschnitt 4) |
| UBound-Statik (R9) | `tests/run-tests.js` als weitere Regelgruppe | eine Regel, alle Include-Dateien |
| Streaming-Rezept (Issue #1) | Wiki „JavaScript Communication" + Troubleshooting | Rezept-Text in dieser Welle; der Code dafür (async + Warteschlange) steht seit Wave 7 |

## 8. QA-Stand der Bilder (diese Stage)

Beide Wave-7-Nachweise (`framenavigation-proof.png`, `scriptqueue-proof.png`) wurden in
dieser Stage durch einen Betrachter mit Bildeingabe gegen `DESIGN.md` geprüft: dunkle
Matte, eine grüne Akzentfläche je Bild (der eine Button), Messwerte in Mono-Zeilen,
keine Verläufe, keine Kartenreihen — **PASS**, kein `REJECT: AI-SLOP`. Vorbehalt: der
Betrachter dieser Stage ist nicht kontextlos (er kennt die Erwartung); der frische
Durchgang bleibt in R4 vermerkt. Das Bild der Script-Warteschlange trägt mit
„queue open: 2" den Beweis von R2 in sich: zwei Zeilen, die nach den
Zeitüberschreitungen offen blieben.
