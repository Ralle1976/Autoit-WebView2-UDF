# EGM Stufe 2 — Urteil über den Entwurf der nächsten Welle

**Stand:** 2026-12-10 · **Kein Produktcode** · **Regeln:** `REGELWERK.md` · **Prüfungen:** `ACCEPTANCE_TESTS.md`, Abschnitt J

Diese Datei ersetzt den Entwurf vom selben Tag, der bis dahin `SPEC_WALL.md` § 13 ausmachte.
Sie enthält das Urteil und seine Messwerte; die Regeln der nächsten Welle stehen in
`REGELWERK.md`. „Gemessen" heißt: an der echten Runtime 158.0.4370.61 unter AutoIt 3.3.16.1,
x64 und x86, soweit nichts anderes dabei steht.

## 1. Urteil

**Zurückgewiesen, wie er geschrieben steht.** Stufe 3 ist erst mit den Regeln des
Regelwerks frei.

Drei Audits haben den Entwurf angegriffen: ein Käufer-Audit aus der Sicht eines kritischen
Unternehmenskunden, ein Architekten-Audit aus der Sicht eines Chefarchitekten und ein
Cross-Family-Audit (zweite Modellfamilie, Live-Sonden M1–M7, AutoIt 3.3.18.0). Jeden Befund
habe ich am Code nachgelesen und an der Runtime nachgemessen. Alle drei kommen an vier
Stellen zum gleichen Ergebnis:

| Teil | Der Entwurf sah vor | Was die Messung zeigt |
|---|---|---|
| Rahmen-Richtlinie | Das Ereignis je Rahmen ersetzt das WebView2-weite Ereignis; der Rückruf bekommt vier Argumente | Ein Rückruf mit drei Parametern meldet eine grüne Registrierung und läuft nie (M6). Rahmen, die vor dem Aufruf bestanden, verlieren jeden Schutz. Liest der Rahmen-Handler nur, lädt der Rahmen, obwohl das weite Ereignis abbricht (Matrix 2.2). |
| Warteschlange | Beantwortete aufgegebene Zeilen räumen sich beim Pumpen | Die Zeile eines wartenden Aufrufs räumt sich heute schon. Was bleibt, ist jede Zeile eines asynchronen Aufrufs, beantwortet oder nicht (M2). |
| Pump-Aufruf | Der asynchrone Rückruf kommt nur, wenn jemand Nachrichten verteilt | Er kommt ohne jeden Aufruf der UDF (M1). Die Prämisse ist falsch. |
| Sicherheit | — | Drei Lücken am Code: Ein zweiter Prozess schiebt einer Erzeugung einen Zeiger unter (gemessen); Nachrichten erreichen den Rückruf ohne Herkunft (gemessen: nur das oberste Dokument sendet); die DLL-Suche fällt auf System- und Profilordner zurück (am Code gelesen). |

**Ein Befund kommt vor allen anderen, und keines der Audits hatte ihn.** Ein wartender
Aufruf kann die Antwort einer anderen Anfrage als seine eigene ausliefern (M9, x64 und
x86): Die Warteschleife behält den Feldindex ihrer Zeile über die Nachrichtenverteilung.
Fällt in dieser Zeit eine Zeile davor weg und rückt eine bereits beantwortete an ihre
Stelle, liest der Aufruf deren Antwort — gemessen nach 21 ms statt nach dem Zeitlimit.
Es gehören eine verspätete Antwort einer aufgegebenen Anfrage und ein Rückruf dazu, der
während des Wartens eine weitere Anfrage stellt. Das ist die Fehlerart, die Welle 7
beseitigen wollte; das Wiki verspricht sie als beseitigt. Darum ist S-SQ-10 der erste
Schnitt von Stufe 3.

**Was aus dem Entwurf bleibt:** der Rahmenname als viertes Argument; der Name als
Seiteninhalt und nicht als Identität; die Zahl der offenen Anfragen als öffentliche
Funktion; die Pflicht, dass jede Prüfung vor dem Bau rot ist.

**Was an den Befunden berichtigt wurde:**

- `LANDKARTE.md` liest das Nachweisbild von Welle 7 falsch: „queue open: 2" sind zwei
  *beantwortete* asynchrone Aufrufe. Das Bild beweist die Lücke, zu der es gehört — nur
  mit anderem Grund.
- „Beantwortete Zeilen werden nie frei" gilt für asynchrone Anfragen. Ein wartender Aufruf
  entfernt seine Zeile selbst.
- Die Regel, die der Entwurf berichtigt, ist S-FNAV-2 (Registrierung), nicht S-FNAV-3.
  `LANDKARTE.md` und `RAHMENPLAN.md` nennen die falsche Kennung.
- „Nachrichten ohne Herkunft" wiegt leichter als vermutet: Auf dieser Runtime erreicht nur
  das oberste Dokument das Nachrichten-Ereignis.

**Neu gegenüber den drei Audits** (alles gemessen): der vertauschte Index (M9); die
Abbruch-Matrix, die den Entwurf „ein Ereignis je Rahmen" widerlegt; ein abgebrochener
Rahmen meldet seine erste Navigation als Erfolg; die Fälschung der Erzeugungsmeldung aus
einem zweiten Prozess trifft auch über Prozessgrenzen; der Standard-Ordner teilt einen
Browserprozess und bleibt nach einem Absturz bis zu einer Minute gesperrt; die Werte eines
hängenden Renderers (M8); `Call()` meldet eine falsche Argumentenzahl ohne Nebenwirkung;
beide Rahmen-Ereignisse nennen dieselbe Navigations-Kennung (M10).

## 2. Messwerte

### 2.1 Skript, Warteschlange, Erzeugung

| Messung | x64 | x86 |
|---|---|---|
| M1a — `Sleep(20)`-Kreis ohne Aufruf der UDF: asynchrone Antwort nach | 20 ms | 21 ms |
| M1b — enger Kreis ohne `Sleep` | nach 1 ms | nach 1 ms |
| M1c — nativer Block von 1000 ms | in dem Block kommt nichts, danach (Schritt 1052 ms) | ebenso (1054 ms) |
| M2 — 1 000 asynchrone Aufrufe je Block; Zeit je Aufruf beim Ausgeben, Block 1 → 2 → 3 | 1,36 → 3,81 → 6,39 ms; Arbeitsspeicher +0,8 MB | 1,78 → 5,02 → 8,40 → 11,65 ms (Block 4); +1,4 MB |
| M3a — wartender Aufruf im Skript-Rückruf, Zeitlimit 1000 ms | `@error = 4` nach 1005 ms | nach 1007 ms |
| M3b — wartender Aufruf im Nachrichten-Rückruf | nach 1003 ms | nach 1004 ms |
| M4 — Script 5 s, Zeitlimit 300 ms | `@error = 4` nach 307 ms | ebenso |
| M4, M7 — nach `_WebView2_Close` | Die Runtime ruft den offenen Handler in Close (7 ms) mit `null`, HRESULT 0; 6,5 s später kommt nichts nach | ebenso (8 ms) |
| M7 — asynchrone Anfrage mit Rückruf, Close vor der Antwort | Der Nutzer-Rückruf läuft in Close: `null`, `True` | ebenso |
| Zwei Instanzen: C scriptet 5 s lang, D antwortet währenddessen | nach 10 ms und 10 ms | nach 11 ms und 11 ms |
| M6 — Rückruf mit vier Pflichtparametern | `True`, `@error = 0`; Rückruf 0-mal; Rahmen lädt nicht | ebenso |
| M8 — Renderer in einer Endlosschleife | wartender Aufruf `@error = 4` nach 1006 ms; die Seite antwortet danach nicht (1509 ms); Close 8 ms | 1008 ms; 1510 ms; 8 ms |
| M9 — Warten über den Index | Antwort der anderen Anfrage nach 21 ms, `@error = 0` | ebenso |
| Ein wartender Aufruf, Warteschlange leer | 10,86 ms | 11,07 ms |

Zu M8: Die offenen Anfragen werden in Close beantwortet, danach bleiben 3 Zeilen in der
Schlange. Eine Anfrage, die vor dem Hängen lief, beantwortete die Runtime binnen einer
Sekunde mit `{}` und Erfolg — für ein Script, das nicht mehr lief.

M2 wächst linear mit der Zahl der Zeilen: rund 2,5 ms je 1 000 Zeilen auf x64, rund 3,3 ms
auf x86. Das Cross-Family-Audit maß unter AutoIt 3.3.18.0 dieselben Fälle und dazu den
großen Fall: 12 000 asynchrone Aufrufe kosten 1,80 → 25,71 → 39,74 ms je Aufruf bei
+25,9 MB, 12 003 von 12 003 sind beantwortet, keine Zeile ist frei. Sein Warten aus einem
Rückruf blockiert 5,5 s (10,6 s mit zweien). Wo beide gemessen haben, decken sich die
Werte. Der wartende Aufruf kostet rund 11 ms, weil seine Schleife je Runde 10 ms schläft —
ein eigener Hook, kein Teil dieser Welle.

### 2.2 Abbruch-Matrix der Rahmen (neun Zellen, x64 und x86, gleiche Ergebnisse)

| Weites Ereignis | Ereignis je Rahmen | Rahmen lädt |
|---|---|---|
| nicht registriert | liest nur | ja |
| nicht registriert | bricht ab | nein |
| nicht registriert | ohne Lesen und Schreiben | ja |
| bricht ab | nicht registriert | nein |
| bricht ab | liest nur | **ja** |
| bricht ab | schreibt `Falsch` | ja |
| bricht ab | schreibt `Wahr`, dann `Falsch` | ja |
| bricht ab | bricht ab | nein |
| liest nur | bricht ab | nein |

Vier Beobachtungen dazu:

- `FrameCreated` kommt vor dem ersten `NavigationStarting` des Rahmens: Wer dort registriert,
  erfasst auch das erste Dokument. Das weite Ereignis kommt vor dem Ereignis je Rahmen.
- Der erste Auftrag eines Rahmens meldet in `NavigationCompleted` Erfolg (`isSuccess = 1`,
  `webError = 0`), auch wenn er abgebrochen wurde; ein späterer Auftrag meldet `webError = 14`.
  Ein geladener Rahmen wird über eine Nachricht seines Inhalts nachgewiesen, nie über die
  Erfolgs-Kennung.
- Ist ein Handler je Rahmen registriert, zählt nur sein geschriebenes Cancel.
- Beide Ereignisse nennen für dieselbe Navigation dieselbe Kennung (M10): 33 von 33
  Navigationen in elf Läufen (sechs Modi, x64 und x86; ein Modus nur x64), keine Abweichung. Das weite kommt zuerst, das
  zweite folgt nach 0 bis 1 ms. Das oberste Dokument selbst löste das weite Ereignis nicht aus.
  Daran erkennt das weite Netz, ob ein Rahmen mit eigenem Handler die Navigation übernimmt
  (`REGELWERK.md`, S-FNAV-9).

### 2.3 Sicherheit und Ordner

| Messung | Ergebnis |
|---|---|
| Erzeugungsmeldung, gefälscht aus einem zweiten Prozess (x64, x86) | Die Erzeugung nimmt den Wert als Umgebungszeiger an: `ready = True`, Zeiger `0x1234`, 1142 ms und 1198 ms nach dem Start. Die Absage-Meldung setzt jeden Fehlercode. |
| Herkunft der Nachrichten | Nur das oberste Dokument erreicht das Ereignis. `data:`-, `about:blank`- und `srcdoc`-Rahmen melden über das obere Fenster, nicht an die UDF. `NavigateToString` meldet `about:blank`. |
| Zwei Programme mit dem Standard-Ordner | *Ein* Browserprozess, dem ersten gehörend (Erzeugung 432 ms und 296 ms). |
| Start nach erzwungenem Ende | Ruhige Seite: frei bei 5 s (429 ms). 3 000 nie beantwortete Anfragen: frei bei 6 s (449 ms). Ein Wirt, den der Läufer mitten im Soak beendet: neun Versuche von 0 s bis 48 s mit `@error = 4`, `@extended = 0x800700AA` verweigert, frei bei 54 s (434 ms). Im zweiten Lauf frei nach 36 s. |
| 300 Rahmen erzeugt und entfernt | Mit Freigabe des Rahmen-Verweises kein Zuwachs an Arbeitsspeicher; ohne Freigabe 180 KB je 200 Zyklen auf x64, 128 KB auf x86. |

Warum die Runtime den Browserprozess nach dem Tod des Wirts manchmal sofort beendet und
manchmal erst nach rund 50 s, ist nicht geklärt. Das Rezept für den Aufrufer ist in beiden
Fällen dasselbe: warten und erneut versuchen.

## 3. Issue #1

Rezept und lauffähige Demo gibt es: `_WebView2_InjectValuePoller()` injiziert in jedes
Dokument ein Script, das die genannten Werte liest und über die Nachrichten-Brücke postet
(README „Option C", Wiki „JavaScript Communication",
`Examples/Example_ScriptInjection.au3 /proof`). Nachgemessen x64 und x86: `RESULT: ALL CHECKS
PASSED`, 102 Nachrichten. Eines Pump-Aufrufs bedarf es nicht. Offen ist allein die Antwort;
sie folgt dem Go des Maintainers. Entwurf:

> Thanks for the report. Reading values that change every ~100 ms on a page you do not own
> is what the value poller is for — no pump, no loop of your own:
>
> ```autoit
> _WebView2_SetMessageCallback($aWebView, "_OnValues")
> _WebView2_InjectValuePoller($aWebView, ["speed", "dist"], 100)
> _WebView2_Navigate($aWebView, "https://example.com/dashboard")
> ```
>
> The injected script posts one JSON object per tick and the callback receives it. Keep your
> usual message loop (`GUIGetMsg()` or `Sleep`); AutoIt delivers the callback on its own.
> A callback only stays away while the script is inside a long native call. Details: wiki,
> "Reading Values From a Page You Do Not Own"; runnable demo:
> `Examples/Example_ScriptInjection.au3 /proof`.

## 4. Vier-Linsen-Reflexion

**Experte.** Zwei Schichten sind das Mindeste: Das weite Ereignis kennt den Rahmen nicht,
das Ereignis je Rahmen die alten Rahmen nicht. Bei der Warteschlange genügt das Aufräumen
an Punkten, die es schon gibt; kein Zeitgeber, keine neue öffentliche Funktion außer der
Zählung. Der vertauschte Index ist eine Zeile: Nachschlagen nach Nummer vor jedem Lesen.

**Blinder Fleck.** (1) Zweimal stand eine falsche Sonde hinter einem überraschenden Wert:
Die erste Fälschungsmessung zeigte „nicht angeliefert", der erste Lauf zum hängenden
Renderer „0 Zeilen" — erst die korrigierten Sonden ergaben das wahre Bild. (2) Die x86-
Zellen eines Laufs waren keine Messungen, sondern Verweigerungen der Runtime; daraus wurde
der Standard-Ordner. (3) Ein später Aufruf der Richtlinie mit Rückruf blockiert bestehende
Rahmen bis zum Neuladen; das ist gewollt und steht auf der Console. (4) Der Rückfall der
Argumentenzahl ruft einen Rückruf zweimal, der selbst `0xDEAD` und `0xBEEF` setzt —
pathologisch, akzeptiert. (5) Wann die Runtime ein Handler-Objekt freigibt, ist nur durch
Abwesenheit von Abstürzen belegt; die Soaks sind die Nachprüfung. (6) Die Dauer der
Ordnersperre ist gemessen, ihre Ursache nicht. (7) Das Regelwerk selbst hatte nach dem
Niederschreiben eine Lücke, gefunden am Abbau-Pfad: „drei Handler-Objekte je Instanz, die
Instanz im Objekt" hätte zwei Objekte je Instanz nie freigegeben und die Tabelle hätte einen
Zeiger, den die Runtime erneut vergibt, für die alte Instanz gehalten. Berichtigt in
S-FNAV-12 und S-X-11 — gelesen, nicht gemessen.

**Nah, mittel, fern.** Nah: Warten nach Nummer kommt vor den Lebenszyklus, denn jedes
Aufräumen verschiebt Zeilen. Mittel: drei neue kleine Dateien statt Zeilen in vollen; die
eine Ausnahme ist `_WebView2_Close` in der vollen `WebView2_Native.au3`, das den Modulen das
Schließen meldet — höchstens zehn Zeilen (S-X-11 im `REGELWERK.md`).
Fern: drei Brüche für Bestand (DLL-Suche, kein Rückruf in Close, später Aufruf der
Richtlinie) verlangen eine Migrationsnotiz; das Pump-Veto ändert den Meilenstein.

**Advocatus Diaboli.** Der Plan scheitert, wenn Stufe 3 das weite Netz als „alt" weglässt —
dann sind alte Rahmen wieder schutzlos (deshalb ist der späte Aufruf eine Prüfung). Er
scheitert, wenn das Handler-Objekt innerhalb von `Invoke` freigegeben wird — dann stürzt der
Wirt nach Massenaufrufen ab (deshalb Soaks und die Regel „nie in `Invoke`"). Er scheitert,
wenn die Pflichten aus `REGELWERK.md` Abschnitt 6 liegen bleiben — dann verspricht die Doku
einen Vertrag, den der Code nicht hält (deshalb sind sie Teil des Abschlusses). Er
scheitert, wenn die Tabelle der Instanzen das Schließen nicht erfährt — dann hält sie einen
Zeiger für eine Instanz, die es nicht mehr gibt (darum S-X-11).

## 5. Reihenfolge von Stufe 3

Jeder Schnitt ist eine eigene Folge von Commits mit eigenen Dateien und endet mit den
Prüfungen aus Abschnitt J von `ACCEPTANCE_TESTS.md`. Erst wenn alle grün sind, ist Stufe 3
abgeschlossen.

| Folge | Schnitt | Dateien |
|---|---|---|
| 1 | S-SQ-10: Warten nach Nummer, roter Selbsttest zuerst | `WebView2_ScriptQueue.au3` |
| 2 | S-SQ-8, S-SQ-9, S-SQ-12, `_WebView2_ScriptQueuePending()` | `WebView2_ScriptQueue.au3`, `WebView2_Execute.au3`, `WebView2_Native.au3` (nur `_WebView2_Close`) |
| 3 | S-FNAV-7 … S-FNAV-12, S-FNAV-SEC-3 | `WebView2_Frames.au3` (neu), `WebView2_FrameNavigation.au3`, `WebView2_Native.au3` (nur `_WebView2_Close`) |
| 4 | S-SQ-11 | `WebView2_Reentrancy.au3` (neu) |
| 5 | S-SEC-6 | `WebView2_Notify.au3`, `WebView2_Callbacks.au3` (nur Umzug heraus), `src/WebView2Helper.c` — ein Export für den Ergebniscode; die Hilfs-DLL wird neu gebaut, x86 und x64 |
| 6 | S-SEC-7 | `WebView2_Native.au3`, `WebView2_Callbacks.au3` |
| 7 | S-SEC-8 | `WebView2_WebMessage.au3` (neu) |
| 8 | Pflichten aus `REGELWERK.md` Abschnitt 6 | Wiki, `SECURITY.md`, `CHANGELOG.md`, `README.md` |

Die Meldung des Schließens in `_WebView2_Close` ist die eine Ausnahme von S-X-6 (Folge 2
und Folge 3): Vor dem Schließen des Controllers meldet es der Warteschlange die Instanz,
danach vergisst es ihre Zeile in der Tabelle der Rahmen (S-X-11).

**Nicht Ziele dieser Welle:** Rahmen-Enumeration; Zulassungsliste nach Name oder Ursprung
als UDF-Funktion; Pump-Aufruf; kürzere Wartezeit des wartenden Aufrufs; neue Vorgabe für den
Ordner (Entscheidung des Maintainers).
