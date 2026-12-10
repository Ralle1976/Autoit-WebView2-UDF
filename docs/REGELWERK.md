# Regelwerk der nächsten Welle

**Stand:** 2026-12-10 · **Kein Produktcode** · **Urteil und Messwerte:** `EGM_STUFE2.md` · **Prüfungen:** `ACCEPTANCE_TESTS.md`, Abschnitt J

Die Regeln der nächsten Welle. Jede trägt eine Kennung (S-…) und wird in Abschnitt J von
`ACCEPTANCE_TESTS.md` nachgeprüft. „Heute" meint den Stand von Welle 7; Vtable-Indizes nach
SDK 1.0.3650.58 (Lieferstand `bin/webview2.nupkg`). Die Regeln der Wellen 1 bis 7 stehen in
`SPEC_WALL.md`; die dort berichtigten stehen hier.

## 1. Rahmen-Richtlinie

### 1.1 Schnitt

| Kennung | Funktion | Rückgabe bei Erfolg |
|---|---|---|
| S-FNAV-1 | `_WebView2_SetFrameNavigationPolicy($vWebView2 [, $vPolicy = "deny"])` | `True` — unverändert |

| Kennung | Regel |
|---|---|
| S-FNAV-2 (berichtigt) | Bis zum ersten Aufruf wird kein Ereignis registriert. Der Aufruf registriert das weite Ereignis `add_FrameNavigationStarting` (Index 17) und `add_FrameCreated` des WebViews (`ICoreWebView2_4`, Index 73) je Instanz einmal. Für jeden erzeugten Rahmen kommt `add_NavigationStarting` hinzu (S-FNAV-8). |
| S-FNAV-7 | Der Rückruf der Rahmen bekommt vier Argumente: `$sUri`, `$bUserInitiated`, `$bIsRedirected`, `$sFrameName`. Nur ein explizites `True` lässt die Navigation zu. Ein Rückruf mit drei Parametern bleibt gültig: Schlägt der Aufruf mit vieren fehl (`@error = 0xDEAD`, `@extended = 0xBEEF` — gemessen an M6, ohne Nebenwirkung), ruft die UDF ihn mit dreien und schreibt eine Zeile auf die Console je Instanz. Der Rückruf des obersten Dokuments bleibt bei drei Argumenten (S-NAV-7 unverändert). Kein Bruch für den Bestand. |

### 1.2 Verhalten

| Kennung | Regel |
|---|---|
| S-FNAV-8 | **Zwei Schichten.** Die erste ist das weite Netz: Das WebView2-weite Ereignis bleibt registriert, ruft den Rückruf nie und liest keinen Namen. Es entscheidet nur für Rahmen ohne eigenes Ereignis. Die zweite ist der einzelne Rahmen: In `FrameCreated` holt die UDF den Rahmen aus `get_Frame` und registriert dort `add_NavigationStarting` (`ICoreWebView2Frame2`, Index 11) sofort, dazu `add_FrameCreated` des Rahmens selbst (`ICoreWebView2Frame7`, Index 30) für verschachtelte Rahmen; den Verweis auf den Rahmen gibt sie danach frei. Der Handler des Rahmens entscheidet allein über diesen Rahmen: Er liest Adresse, Klick- und Umleitungs-Kennzeichen aus den Argumenten und den Namen aus dem Absender, folgt den Regeln von S-FNAV-3 und schreibt bei jeder Navigation `put_Cancel(Not $bAllow)`, genau einmal und ausdrücklich. Schreibt er nichts, lädt der Rahmen — auch wenn das weite Netz abbricht (Matrix in `EGM_STUFE2.md` 2.2). |
| S-FNAV-9 | **Rahmen ohne eigenes Ereignis** — sie bestanden vor dem ersten Aufruf der Richtlinie, ihre Registrierung schlug fehl, oder sie liegen in einem Rahmen ohne `Frame7` — entscheidet das weite Netz: `"deny"` bricht ab, eine Ursprungsliste bricht ab, was nicht auf ihr steht, `"allow"` lässt laufen, ein Rückruf bricht ab, weil er den Namen nicht sehen kann. **Die Zeile auf der Console** kommt je Instanz einmal und ohne Seiteninhalt: `A frame was canceled because the frame policy cannot see it: call the policy before the first navigation, or reload the page.` Beide Ereignisse nennen für dieselbe Navigation dieselbe Kennung, das weite zuerst (M10). Daran erkennt das weite Netz, ob ein Rahmen mit eigenem Ereignis die Navigation übernimmt: Hat die Instanz keinen solchen Rahmen, steht die Zeile sofort. Sonst merkt es sich die Kennung; meldet der Handler des Rahmens dieselbe, ist mit dem Namen entschieden, und die Merkung verschwindet. Steht sie noch beim nächsten weiten Ereignis, kommt die Zeile dann. Ein Rahmen, den der Rückruf zulässt, bekommt so nie eine falsche Zeile. Der Handler des Rahmens kennt seine Instanz nicht und löscht die Merkung in allen Instanzen mit derselben Kennung; das kostet nur, wenn zwei Instanzen mit getrennten Browserprozessen dieselbe Kennung führen — dann kann eine Zeile ausbleiben. Für jedes nach dem Aufruf erzeugte Dokument gilt die Richtlinie vollständig. |
| S-FNAV-10 | Der Name ist Seiteninhalt und keine Identität: Er wird bei jeder Navigation aus dem Absender gelesen, nirgends gespeichert und erreicht nur den Rückruf. Zwei Rahmen dürfen denselben Namen tragen, ein namenloser liefert `""`. Die UDF baut keine Zulassungsliste nach Name — ein Rückruf, der Namen vergleicht, sind drei Zeilen beim Aufrufer. |
| S-FNAV-11 | Vor der Registrierung fragt die Funktion die Fähigkeit der Runtime ab: `ICoreWebView2_4` auf dem WebView, `ICoreWebView2Frame2` und `ICoreWebView2Frame7` je Rahmen. Fehlt `ICoreWebView2_4`, schlägt die Funktion fehl, und nichts ist registriert. Fehlt `Frame2` für einen Rahmen, bleibt er ohne eigenes Ereignis (S-FNAV-9). Fehlt `Frame7`, gilt das für die verschachtelten Rahmen. |
| S-FNAV-12 | Drei Handler-Objekte gibt es für den ganzen Prozess — wie bei den anderen Ereignissen der UDF —, keines je Instanz und keines je Rahmen: das weite Ereignis, die Rahmen-Erzeugung (dasselbe Objekt für das WebView und für jeden Rahmen) und die Rahmen-Navigation. Es gibt keine Rahmentabelle, kein `add_Destroyed`, kein `add_NameChanged`, kein `IsDestroyed`. Je Instanz steht eine Zeile in der Tabelle des Rahmen-Moduls: registriert, ob ein Rahmen der Instanz ein eigenes Ereignis hat, die Merkung von S-FNAV-9 und ob ihre Zeile geschrieben wurde — kein Zeiger auf einen Rahmen. Der Handler eines Rahmens kennt seine Instanz nicht, der Absender ist der Rahmen. `_WebView2_Close` vergisst die Zeile (S-X-11), damit ein Zeiger, den die Runtime erneut vergibt, nicht für die alte Instanz gehalten wird. Den Verweis auf den Rahmen gibt die UDF nach der Registrierung frei. Gemessen (`EGM_STUFE2.md` 2.3): Ohne diese Freigabe wächst der Wirt mit jedem Rahmen. |

Restrisiko: Kehrt eine künftige Runtime die Reihenfolge der beiden Ereignisse um, gewinnt der
Abbruch des weiten Netzes über die Erlaubnis des Rahmens. Die erste neue Prüfung des
Rahmen-Beispiels (AT-67) fällt dann rot aus.

### 1.3 Fehler, Sicherheit, Nachweis

| Funktion | `@error` | `@extended` | Bedeutung |
|---|---|---|---|
| `_WebView2_SetFrameNavigationPolicy` | 2 | 2 | Die Runtime kennt kein `ICoreWebView2_4` (ab 1.0.902.49); nichts ist registriert. Neu |

Die übrigen Fehlerfälle (1/1, 1/2, 2/1) bleiben.

| Kennung | Invariante |
|---|---|
| S-FNAV-SEC-3 | Ein Rahmen ohne eigenes Ereignis wird nie vom Rückruf entschieden und nie ohne Entscheidung geladen: Das weite Netz bricht ab, was es nicht sicher zulassen kann. |
| S-FNAV-SEC-4 | Der Rahmenname gilt als unvertraut; die UDF schreibt ihn nicht auf die Console und gibt ihn nur an den Rückruf des Aufrufers. |
| S-FNAV-D-4 | `Examples/Example_FrameNavigation.au3 /proof <Verzeichnis>` zeigt den Namen, den späteren Aufruf der Richtlinie, ein gemischtes Dokument und einen Rückruf mit drei Parametern. 27 `PASS`-Zeilen: 17 bisherige, 10 neue (AT-67). |

## 2. Warteschlange

### 2.1 Heute

| Vorgang | Folge |
|---|---|
| Wartender Aufruf, die Antwort kommt | Die Warteschleife entfernt die Zeile selbst. Nichts bleibt. |
| Asynchroner Aufruf, mit oder ohne Rückruf | Die Antwort füllt die Zeile, der Rückruf läuft — die Zeile bleibt für die Prozesslaufzeit. |
| Der Aufruf gibt auf, die verspätete Antwort kommt | Die Zeile bleibt bis zum nächsten neuen Aufruf. |
| Die Anfrage antwortet nie | Die Zeile bleibt. Nach dem Schließen ruft die Runtime den Handler noch: `null`, HRESULT 0 — bei einer asynchronen Anfrage samt Nutzer-Rückruf, *innerhalb* von `_WebView2_Close`. |
| Hängender Renderer | Der wartende Aufruf endet mit Fehler 4; in Close werden die offenen Anfragen mit `null` beantwortet; die Zeilen bleiben (M8: 3). |
| Während des Wartens fällt davor eine Zeile weg | Der Aufruf liefert die Antwort einer anderen Anfrage (M9). |
| Zählung | `_WV2SQ_Pending()` zählt jede Zeile, auch eine beantwortete. |

Dazu zwei Schwächen im Bau: Die Kapazität wächst um eins (`ReDim`, sobald die Schlange
voll ist — bei 1 000 Anfragen 999-mal), und `_WV2SQ_Drop` verschiebt alle folgenden Zeilen.

### 2.2 Regeln

| Kennung | Regel |
|---|---|
| S-SQ-10 | **Warten nach Nummer.** Die Warteschleife erreicht ihre Zeile bei jedem Zugriff über die Nummer ihrer Anfrage; kein Index überlebt eine Nachrichtenverteilung. Heute (M9): Antwort der anderen Anfrage nach 21 ms. Künftig: Fehler 4 nach dem Zeitlimit — oder die eigene Antwort, wenn sie kommt. |
| S-SQ-8 | **Lebenszyklus.** Eine Zeile lebt vom Aufruf bis zur Übergabe ihrer Antwort: an den wartenden Aufruf, an den Rückruf oder an niemanden (aufgegeben oder geschlossen). Nach der Übergabe ist ihr Inhalt sofort frei, und die Zeile geht am nächsten Aufräumpunkt weg. Aufräumpunkte liegen immer außerhalb von `Invoke`: am Eingang von `_WV2SQ_New`, am Ende jeder anderen Antwort und am Ende von `_WebView2_Close`; ein Durchgang räumt alles in einem Zug. Nie geht die Zeile weg, deren Handler gerade gerufen wird. `_WebView2_ScriptQueuePending()` zählt die Anfragen ohne Antwort, prozessweit über alle Instanzen. |
| S-SQ-9 | **Schließen.** Jede Zeile trägt ihre Instanz. `_WebView2_Close` meldet der Warteschlange die Instanz, bevor es den Controller schließt (S-X-11); die Warteschlange kennzeichnet ihre Anfragen ohne Antwort als geschlossen. Kommt die Runtime darauf mit `null` — gemessen tut sie das in Close, auch bei einem hängenden Renderer (M4, M7, M8) —, wird die Antwort eingetragen, kein Rückruf gerufen und die Zeile am Ende von Close entfernt. Antwortet die Runtime nie — nicht gemessen —, bleibt die Zeile mit ihrem Handler-Objekt (S-SQ-5) und wird weiter gezählt. Schlägt das Schließen fehl (Fehler 2), nimmt `_WebView2_Close` die Meldung zurück. Nach dem Schließen gibt es keine Zeile der Instanz mehr, die eine Antwort bekommen hat, und keinen Rückruf aus oder nach Close. |
| S-SQ-11 | **Kein Warten aus einem Rückruf.** Ein wartender Skript-Aufruf aus einem Rückruf der UDF endet sofort: `@error = 4`, `@extended = 0x80010001` (`RPC_E_CALL_REJECTED`), eine Zeile auf der Console je Prozess. Die Antwort kommt dort nicht an (M3). Die Dom-Funktionen reichen Fehler und Erweiterung durch. Der Zähler wird von jedem Handler erhöht, der Nutzer-Code ruft. Gemessen sind der Skript- und der Nachrichten-Rückruf (M3a, M3b); die übrigen Rückrufe werden in Stufe 3 nachgemessen, bevor der Zähler für sie gilt. |
| S-SQ-12 | **Gleicher Aufwand.** Die Kapazität verdoppelt sich, statt um eins zu wachsen. Nachweis mit 12 000 asynchronen Aufrufen je Architektur: Die Zeit je Aufruf im letzten Block ist höchstens doppelt so hoch wie im ersten, am Ende sind 0 Anfragen offen, der Zuwachs an Arbeitsspeicher wird gemeldet. |
| S-SQ-5 (berichtigt) | Eine Anfrage ohne Antwort behält ihre Zeile und ihr Handler-Objekt: Die Runtime hält den Zeiger. Nach der Antwort gilt S-SQ-8. |
| S-SQ-6 (berichtigt) | `_WebView2_ExecuteScriptAsync()` ruft `$fCallback` mit `($sResult, $bSuccess)` auf, auf dem UI-Thread innerhalb des Completion-Handlers. Die Antwort kommt ohne Zutun des Skripts: AutoIt verteilt die Nachrichten in `Sleep` und zwischen seinen Anweisungen (M1a, M1b). Sie kommt nicht, solange das Skript einen nativen Aufruf nicht verlässt (M1c), und nicht für eine Instanz, die vor der Antwort schließt (S-SQ-9). |

| Funktion | `@error` | `@extended` | Bedeutung |
|---|---|---|---|
| `_WebView2_ExecuteScript` | 4 | 0x80010001 | Aus einem Rückruf heraus gerufen; sofort, ohne Zeitlimit. Neu |
| `_WebView2_ScriptQueuePending` | — | — | meldet keinen Fehler |

Am Ende eines ruhigen Skripts steht höchstens eine erledigte Zeile ohne Inhalt.

### 2.3 Sicherheit und Nachweis

| Kennung | Invariante |
|---|---|
| S-SQ-SEC-2 (ersetzt) | Das Handler-Objekt einer Zeile wird außerhalb von `Invoke` freigegeben, nachdem die Antwort übergeben ist — nie, während die Runtime es ruft, nie bei einer Anfrage ohne Antwort. |
| S-SQ-D-2 | `Examples/Example_ScriptQueue.au3 /proof <Verzeichnis>` zeigt die offenen Anfragen nach jedem Schritt. 28 `PASS`-Zeilen: 21 bisherige, 7 neue (AT-70). |

## 3. Kein Pump-Aufruf — Veto gegen S-PUMP-1 bis S-PUMP-4

`_WebView2_Pump()` wird nicht gebaut; die vier Kennungen sind aufgehoben.

- Die Prämisse stimmt nicht. M1: Die asynchrone Antwort kommt in einem `Sleep`-Kreis ohne
  Aufruf der UDF nach 20 ms, im engen Kreis nach 1 ms.
- Der Nutzerfall von Issue #1 ist ohne Pump gelöst und nachgewiesen (`EGM_STUFE2.md` 3).
- Wo der Rückruf wirklich nicht kommt — in einem nativen Block (M1c) —, kann auch kein
  Pump-Aufruf laufen: Das Skript ist blockiert.
- Der Aufruf wäre der neunte Pump-Kreislauf der UDF. Keiner der acht vorhandenen
  (`WebView2_Callbacks.au3` 166, 216, 272; `WebView2_Events.au3` 180;
  `WebView2_Native.au3` 256, 1107; `WebView2_Script.au3` 111;
  `WebView2_ScriptQueue.au3` 202) achtet auf `WM_QUIT` (gelesen am Code, nicht gemessen): Die Nachricht wird entnommen und
  fällt unter den Tisch. Eine öffentliche Funktion würde das erben.
- Das Aufräumen, das der Entwurf an den Pump hängt, erledigen die Aufräumpunkte von S-SQ-8.

Das ändert den Umfang gegenüber dem Meilenstein „öffentliches Pump-Once API"; `ROADMAP.md`
folgt. Erhalten bleibt der Hook, ungebaut: ein ausdrücklicher Verteil- und Aufräumpunkt in
eigener Datei; Rückgabe die Zahl der verteilten Nachrichten; `WM_QUIT` wird erneut
eingestellt, nie verschluckt; nie ein Nutzer-Rückruf innerhalb von `_WebView2_Close`. Eine
Prüfung dazu braucht einen nativen Block als Negativkontrolle — sonst ist sie grün, bevor
etwas gebaut ist.

## 4. Sicherheit: drei Auflagen

Schweregrade nach dem Trust model von `SECURITY.md`. Mittel heißt: Code, der unter demselben
Benutzer läuft, überschreitet eine Grenze, die der Wirt nicht geöffnet hat.

### 4.1 S-SEC-6 — Der Zeiger einer Erzeugung kommt nie aus einer Fensternachricht

**Befund (Mittel).** `_WV2CB_NotifyProc` (`WebView2_Notify.au3` 83–93) übernimmt `lParam`
ohne Prüfung des Absenders, und die Warteschleifen (`WebView2_Callbacks.au3` 164–172,
214–222) lesen den Zeiger daraus. Die Hilfs-DLL meldet `(WPARAM)result` und den Zeiger der Umgebung als
`lParam` (`src/WebView2Helper.c` 115; Zeile 184 meldet den Controller). Gemessen: Ein zweiter Prozess desselben Benutzers postet
die beiden Meldungen mit `lParam = 0x1234` ans Benachrichtigungsfenster — die Erzeugung nimmt
den Wert als Umgebungszeiger an, und die zweite Meldung liefert jeden beliebigen Fehlercode.
Jedes Programm mit der UDF lässt sich so beim nächsten Erzeugen crashen oder irreführen.

**Regel.** Die Fensternachricht weckt nur; Zeiger und Ergebniscode kommen nie aus ihr in die
UDF. Mit Hilfs-DLL liest der wartende Aufruf beides über Exporte der Hilfs-DLL. Die Zeiger
liefert sie heute schon (`WV2Helper_GetEnvironment`, `WV2Helper_GetController`), und der
wartende Aufruf liest sie — aber erst, wenn die Nachricht ausblieb
(`WebView2_Callbacks.au3` 179–187). Den Ergebniscode liefert sie nicht: Er steht nur in der
Nachricht. `src/WebView2Helper.c` bekommt einen Export dafür und wird neu gebaut, x86 und
x64. `_WV2CB_NotifyProc` wertet `lParam` und `wParam` nicht mehr aus.

**Nachweis (AT-75).** Derselbe zweite Prozess, x64 und x86: Die Erzeugung endet mit ihrem
eigenen Ergebnis, `0x1234` erscheint nie. Statische Regel in `run_checks.py`: keine Zeile in
`WebView2_Notify.au3` und in den Warteschleifen liest `lParam` oder das Ergebnis aus
`wParam` der beiden Meldungen.

### 4.2 S-SEC-7 — DLL-Suche ohne System- und Profilordner

**Befund (Mittel).** Die UDF sucht `WebView2Loader.dll` und `WebView2Helper.dll` im Ordner
des Skripts und dessen `bin`- und `Include`-Ordnern, danach aber auch im Systemordner, in
`System32` und `SysWOW64` und unter dem lokalen Profil (`WebView2_Native.au3` 127–130,
`WebView2_Callbacks.au3` 101–103). Ein Schreibrecht im Profilordner — jedes Programm
desselben Benutzers hat es — genügt, damit jede Anwendung mit der UDF eine fremde DLL lädt.
Ein relativer Pfad in `$sPath` steht vor allen festen Orten der Liste
(`WebView2_Native.au3` 111, `WebView2_Callbacks.au3` 86) und folgt der Suchreihenfolge von
Windows, zu der das Arbeitsverzeichnis gehört (gelesen, nicht gemessen).

**Regel.** Die automatische Suche kennt nur den Ordner des Skripts, `bin` und `Include`,
auch darüber liegend. Ein ausdrücklicher Pfad gilt relativ zu `@ScriptDir`, nie zum
Arbeitsverzeichnis. Die System- und Profilorte entfallen — ein Bruch für Einrichtungen, die
sie nutzen; die Migrationsnotiz steht im `CHANGELOG.md`.

**Nachweis (AT-76).** Statische Regel in `run_checks.py`: In beiden Dateien steht keines der
Makros `@SystemDir`, `@WindowsDir`, `@LocalAppDataDir` in einer DLL-Suche.

### 4.3 S-SEC-8 — Die Herkunft einer Nachricht

**Befund (Niedrig).** Das Nachrichten-Ereignis liest `get_Source` nie; der Rückruf bekommt
nur den Text (`WebView2_Events.au3` 414–453). Auf dieser Runtime erreicht nur das oberste
Dokument das Ereignis, und eine mit `NavigateToString` gesetzte Seite meldet die Herkunft
`about:blank` (`EGM_STUFE2.md` 2.3). Der Rückruf kann nicht prüfen, wer gesendet hat, wenn
das oberste Dokument wechselt.

**Regel.** Der Rückruf bekommt `($sMessage, $sSource)`; ein Rückruf mit einem Parameter bleibt
gültig (derselbe Rückfall wie S-FNAV-7). Nur das oberste Dokument kann senden; eine
Zulassungsliste nach Ursprung bleibt Hook.

**Nachweis (AT-77).** Selbsttest mit einem und zwei Parametern; live: Herkunft `about:blank`
der erzeugten Seite, und die Beobachtung, dass die Rahmen nicht ankommen, als Info-Zeile im
Bericht — ändert die Runtime das, fällt es auf.

### 4.4 Text für `SECURITY.md` (paste-fertig, Pflicht von Stufe 3)

Das veraltete Bullet zu `_WebView2_ExecuteScript()` (Zeilen 122–126) wird ersetzt; die
anderen Bullets kommen neu dazu:

```markdown
* `_WebView2_ExecuteScript()` never returns the late answer of an earlier call: every call
  waits for its own request. A script that ran past its timeout keeps running in the page;
  when it finally answers, the answer is dropped. A request that never answers keeps its row
  in the script queue, because the runtime still holds the pointer to its completion handler;
  closing the instance clears the rows the runtime answers during the close.
* A window message never carries a pointer into the UDF. The result of a creation step is
  read from memory the UDF owns; a posted message only wakes the waiting call.
* The UDF loads `WebView2Loader.dll` and `WebView2Helper.dll` from the directory of the
  script and its `bin` and `Include` folders. It does not fall back to the system directory
  or to a folder in the user profile. Keep those folders writable only for administrators
  and the account that installed the application.
* `window.chrome.webview.postMessage()` reaches the message callback from the top-level
  document only (measured on runtime 158; posts from frames did not arrive). The callback
  receives the source of the document as its second argument. A callback that acts on a
  message compares it with the expected address; a page set with `NavigateToString` reports
  `about:blank`.
* Frame names are page content, not an identity: any page can give a frame any name. Treat
  the name a frame policy callback receives as untrusted input.
* The default user data folder (`@AppDataDir & "\WebView2UDF"`) is shared by every
  application of the same user profile that uses this UDF: one browser process serves them
  all, and they share cookies, storage and sessions. The folder roams with the profile. Pass
  an own folder under `@LocalAppDataDir` for confidential state.
* After a crash the runtime can refuse the next start for up to a minute (`@error = 4`,
  `@extended = 0x800700AA`). Wait and create again.
```

## 5. Der Standard-Ordner (S-UDF-1)

**Fakten.** Die Vorgabe ist `@AppDataDir & "\WebView2UDF"` (`WebView2_Native.au3` 78): ein
Ordner im mit-roamingenden Teil des Profils, für alle Programme desselben Benutzers
derselbe. Was das bedeutet, steht in `EGM_STUFE2.md` 2.3: ein Browserprozess für zwei
Programme, und nach einem Absturz eine Sperre von bis zu einer Minute. Das Wiki nennt
`@LocalAppDataDir` als Vorgabe (`docs/wiki/API-Reference.md` 204). Nichts in Wiki oder
`SECURITY.md` sagt etwas über das Teilen, das Roaming oder die Sperre.
`WebView2_UserDataFolder.au3` prüft nur „Ordner unter einer Datei" (Fehler 7).

**Regel (AT-78).** Fehlertabelle und Troubleshooting nennen Fehler 4 mit
`@extended = 0x800700AA` und das Rezept „warten und erneut versuchen". Das Wiki nennt die
wahre Vorgabe. `SECURITY.md` sagt, was der Standard-Ordner teilt (Abschnitt 4.4).

**Entscheidung des Maintainers (nicht Teil dieser Welle).** Empfehlung: eine neue Vorgabe je
Programm, `@LocalAppDataDir & "\WebView2UDF\" & <Name des Skripts ohne Endung>`, statt des
gemeinsamen Roaming-Ordners. Sie ist ein Bruch für alle, die Zustand im alten Ordner haben;
die Migrationsnotiz nennt den alten Ordner als ausdrückliches Argument.

## 6. Pflichten außerhalb dieser Datei (Stufe 3, verbindlich)

Die Regeln ändern Verträge, die an anderen Stellen beschrieben stehen. Stufe 3 ist erst
abgeschlossen, wenn diese Stellen stimmen:

| Stelle | Heute falsch | Folgt |
|---|---|---|
| `docs/wiki/API-Reference.md` 437–440, 1675–1718 | Rückruf der Rahmen mit drei Argumenten | S-FNAV-7: viertes Argument, drittes optional |
| `docs/wiki/API-Reference.md` 204 | Vorgabe `@LocalAppDataDir` | S-UDF-1 |
| `docs/wiki/JavaScript-Communication.md` 93–96, 162 | Die verspätete Antwort kommt beim nächsten Aufruf; „pumpt, auch wenn das Skript beschäftigt ist" | Welle 7, S-SQ-6 |
| `docs/wiki/Troubleshooting.md` 233 | „ExecuteScript returns the result of an earlier script" | Welle 7; neu: `0x800700AA`, Warten aus einem Rückruf, Suchorte der DLLs |
| `SECURITY.md` 122–126 | Verspätete Antwort | Abschnitte 4.4 und 5 |
| `Include/WebView2_Execute.au3` 78–84 | „The answer arrives when the UDF pumps messages the next time" | S-SQ-6 |
| `Include/WebView2_ScriptQueue.au3` 22–25, 174–176 | Kopfnotiz und Kommentar zum Freigeben | S-SQ-8 |
| `CHANGELOG.md` 152–180 | Rahmen-Richtlinie ohne Name, Warteschlange ohne Lebenszyklus | neue Einträge |
| `docs/RELEASE_CHECKLIST.md` 3, 143–152 | Rückruf der Rahmen ohne Name, Anfrage bleibt für die Prozesslaufzeit, Rückruf „kommt beim nächsten Pumpen"; die Basis `main @ 3b606b7` im Kopf | Abschnitte „Known limits" und Kopf |
| `README.md` | API-Tabelle und Dateibaum ohne die neue Funktion und die neuen Dateien | eine Zeile je Funktion, je Datei |

Dazu zwei Regeln am Bau:

| Kennung | Regel |
|---|---|
| S-X-9 | Jeder lesende Zugriff auf eine Vtable steht mit literalem Index im Code und trägt den Kommentar `<Methode> is at index <n>`. So weit wacht `check_protocol.py` heute schon. Einen Zugriff mit berechneter Stelle (`"ptr[" & …`, `DllStructGetData(…, $i)`) sieht er nicht: Die Regel kennt nur Ziffern. Stufe 3 erweitert sie — ein berechneter Zugriff in einer Include-Datei ist ein Befund. |
| S-X-10 | Neuer Code kommt in eigene Dateien: Registrierung und Nachverfolgung der Rahmen in `WebView2_Frames.au3`, der Verteiler des Nachrichten-Ereignisses in `WebView2_WebMessage.au3`, der Zähler für S-SQ-11 in `WebView2_Reentrancy.au3`. `WebView2_Events.au3` (499 Zeilen), `WebView2_Callbacks.au3` (492) und `WebView2_COM.au3` (605) nehmen keinen neuen Code auf. Der Rückfall der Argumentenzahl ist eine interne Funktion und wird von S-FNAV-7 und S-SEC-8 geteilt. `WebView2_ScriptQueue.au3` hat heute 298 Zeilen und kommt nach Folge 2 auf rund 370 — unter der Grenze von S-X-6; was danach hinzukommt, teilt die Datei. |
| S-X-11 | Die eine Ausnahme von S-X-6, für `WebView2_Native.au3` (1220 Zeilen): `_WebView2_Close` meldet den Modulen das Schließen. Vor dem Schließen des Controllers meldet es der Warteschlange die Instanz (S-SQ-9); schlägt der Aufruf fehl, nimmt es die Meldung zurück. Danach vergisst es die Zeile der Instanz in der Tabelle der Ereignisse — wie heute — und in der des Rahmen-Moduls (S-FNAV-12) und beendet die Anfragen der Warteschlange. Dafür wächst die Datei um höchstens zehn Zeilen; AT-73 begrenzt sie. Sonst nimmt sie keinen neuen Code auf. |
