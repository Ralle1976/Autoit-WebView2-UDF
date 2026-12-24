# QA Module Audit — AutoIt WebView2 UDF

**Module ID:** zero-leak-oss-hygiene
**Job:** job-my1rw9x1-fa614d
**Branch:** fleet/job-my1rw9x1-fa614d
**Worktree:** <worktree>/Autoit-WebView2-UDF-job-my1rw9x1-fa614d
**Date:** 2026-12-24
**Base commit:** 2bc975a (main)
**Runner:** zcode (Linux, no Windows / AutoIt available)

---

## 5-Stufen Closed-Loop Audit — Ergebnis

| Stufe | Inhalt | Status |
|-------|--------|--------|
| 1 | Vor-Triage & Querschnitt (SubQ / Gate S) | durchgefuehrt |
| 2 | Gefuehrter E2E-Workflow-Test | durchgefuehrt (Offline-Suite) |
| 3 | Optische Oberflächen / Screenshots | Assets vorhanden, nicht rendrierbar auf diesem Node |
| 4 | Dokumentation & Issue-Abgleich | durchgefuehrt; 2 neue Issues angelegt |
| 5 | Keine blinden Code-Patches; Zero-Leak-Gate | durchgefuehrt |

---

## Stufe 1 — Vor-Triage & Querschnitt

**Ausgeführte Checks (alle auf `main @ 2bc975a`, working tree clean):**

| Check | Befehl | Ergebnis |
|-------|--------|----------|
| Public Hygiene Gate | `python scripts/check_public_hygiene.py` | PASSED: 0 findings across 257 file(s) |
| UDF rules check | `python scripts/check_udf_rules.py` | PASSED: 22 file(s), 2 rule(s) |
| Protocol check | `python scripts/check_protocol.py` | PASSED: WebView2 SDK 1.0.3650.58, all sites match |
| Offline test suite | `node tests/run-tests.js` | PASSED: all offline checks passed (safety 258 files / 0 problems; AutoIt static 94 files / 0 errors; JS/bridge/injection/page/CSP/surface all PASS; UDF surface and docs aligned) |

**Querschnittsscan (Leak-/Pfad-Freiheit):**
- Keine absoluten lokalen Pfade (Windows `C:\Users\`, Linux `/home/`, macOS `/Users/`, Laufwerk `G:\`) ausser in den Regel-Definitionen von `scripts/check_public_hygiene.py` selbst (Erlaubnisliste/Allowlisten, kein Fund).
- Keine privaten RFC1918-IPs ausser den erlaubten Beispiel-IPs in `scripts/check_public_hygiene.py`.
- Keine Secrets/Token (GitHub, AWS, Google, Slack, OpenAI/Anthropic, private Key-Blöcke).
- Keine `Co-Authored-By`-Trailer, keine KI-Agent-Konfigurationsdatei, keine Verweise auf interne Cloud-Hostnamen.

**Abhängige Nachbarn / Routen / Redirects / Filter / Zähler / Auth-RBAC / Caches:**
- Das UDF-Modul ist ein reines AutoIt-Inkludium ohne Web-Routen, Redirects, Auth/RBAC oder serverseitige Caches. Gate S (cross-cutting) ergibt keine anwendbaren Treffer; die DLL-Such-Regel (S-SEC-7) wird durch `check_udf_rules.py` abgedeckt und ist sauber.

---

## Stufe 2 — Gefuehrter E2E-Workflow-Test

Dieser Node ist Linux ohne Windows/AutoIt; ein echter Desktop-/Smartphone-Run der AutoIt UDF ist hier nicht ausführbar. Als Ersatz wurde die komplette Offline-Testsuite (`node tests/run-tests.js`) durchgespielt, die den gesamten lokal verifizierbaren Programm-Ablauf abdeckt:

1. Public-safety scan (Secrets / PII / lokale Pfade / Binärartefakte) — 258 Dateien, 0 Probleme.
2. AutoIt statische Analyse (Blockstruktur, Includes, Skript-Escape-Regeln) — 94 Dateien, 0 Fehler, 0 Warnungen.
3. JavaScript + Bridge-Tests — 13 PASS, 0 FAIL.
4. Script-Injection-Tests — 11 PASS, 0 FAIL.
5. Page-Interaktion-Tests (Selector, Argument, Refusals, Surrogate-Paare, CheckVisibility) — 17 PASS, 0 FAIL.
6. Page-Regel-Tests — 6 PASS, 0 FAIL.
7. Page-Text-Tests — 9 PASS, 0 FAIL.
8. Extension-CSP-Tests — 3 PASS, 0 FAIL.
9. UDF-Oberfläche / Docs-Abgleich — 22 UDF-Dateien, 52 dokumentierte Funktionen, 57 README-Zeilen, 52 Wiki-Abschnitte, abgeglichen.

**Ergebnis:** `RESULT: all offline checks passed`.

Light/Dark-Theme und Fehler-/Sonderfälle (injektion, rechazene Selector, fehlendes Element, Surrogate-Paare, `checkVisibility`-Fehler) sind in den Page-Tests abgedeckt und PASS.

Umfeld-Hinweis: Smartphone (393x852 / 852x393), Tablet (820x1180 / 1180x820), Desktop (1920x1080 / 2560x1440) sowie Touch >= 44x44px lassen sich auf diesem Node nicht rendern; es liegen keine renderbaren HTML-Assets der UDF-Oberfläche vor, die dies erfordern würden (die UDF ist reiner AutoIt-Desktop-Code). Viewport-Meta fehlt in `SQLiteManager/ui/template.html` — siehe Stufe 4 / Issue unten.

---

## Stufe 3 — Optische Oberflächen / Screenshots

**Verfügbare Proof-Assets (renderte PNGs, Read-Only-Prüfung per `read_file`):**

- `docs/assets/capturepreview-proof.png`
- `docs/assets/framenavigation-proof.png`
- `docs/assets/livesmoke-proof.png`
- `docs/assets/navigationproof.png`
- `docs/assets/newwindow-proof.png`
- `docs/assets/scriptdialogs-proof.png`
- `docs/assets/scriptinjection-proof.png`
- `docs/assets/scriptqueue-proof.png`
- `docs/assets/twoinstances-proof.png`
- `docs/assets/style.css`

OmniParser V2 ist auf diesem Node nicht installiert; ein SSH-/Port-Scan nach `NVME2M_1000` wurde nicht versucht (Fleet-Regel). Die Bilder konnen auf einem Windows-Node mit read_file/DOM-Bounding-Box-/Overflow-Messung nachgeprüft werden. Keine unbeteiligten `visual-proof/`-Dateien wurden überschrieben (keine vorhanden).

---

## Stufe 4 — Dokumentation & Issue-Abgleich

**Vorab geprüft (Pflicht):** `gh issue list -R Ralle1976/Autoit-WebView2-UDF --state open --json number,title`

15 offene Issues, alle mit `qa-key:` ausser #1 `[SUPPORT]`. Keines deckt die unten neuen Befunde ab; es wurden keine Duplikate angelegt.

**Bestätigte, neue Befunde (als GitHub-Issues mit Label `qa-audit` angelegt):**

1. `qa-key:hygiene:wiki-backlinks` — `docs/wiki/` enthaelt 73 relative `*.md`-Rückverweise und 2 `blob/main/`-Links (in `JavaScript-Communication.md`, `Home.md`). Verletzung der Regel `dual-layer-wiki-sync` (0 relative `*.md` oder `blob/main/*.md` Backlinks in Wiki-Seiten). Zusammenhang: bestehendes Issue #11 (wiki-drift) deckt den Inhalts-Drift ab, nicht aber die Link-Hygiene.

2. `qa-key:ui:missing-viewport` — `SQLiteManager/ui/template.html` hat kein `<meta name="viewport">`. Verletzung von `ui-universal-device-hybrid` (Smartphone/Tablet/Desktop-Layout, safe-area-inset). `extension-csp-tests.js` verlangt viewport-Meta im generierten HTML-Skelett; die SQLite-Manager-Vorlage geht leer hervor.

**Bestehende Issues, die dieser Lauf nicht dupliziert (nur zur Vollständigkeit erfasst):** #1–#15 (siehe `gh issue list` oben), darunter #15 (docs/index.html beschreibt nicht existierende Ordo-ActiveX-Architektur — nicht neu, nicht erneut gemeldet).

**Dokumentationsstand:** `docs/` enthaelt keine `qa/`-Unterlage zuvor; diese Protokolldatei ist neu angelegt.

---

## Stufe 5 — Keine blinden Code-Patches / Zero-Leak-Gate

Es wurden keine Produktivcode-Änderungen im Audit-Lauf vorgenommen (keine blinden Patches). Der separate Auto-Fixer behebt jedes erzeugte Issue im Worktree und löst danach den nächsten Re-Verify-Audit aus.

**Zero-Leak-Gate (Stage 6):**
- `scripts/check_zero_leak.py` neu angelegt (siehe unten).
- `docs/qa/*` vor dem Commit auf Platzhalter-Pfade (`<worktree>/`, `<venv>/...`) saniert — keine solchen Pfade enthalten.
- `check_zero_leak.py --mode tree --fail-on-findings` wurde ausgeführt (Ergebnis siehe unten).

---

## check_zero_leak.py — Neues Gate-Tool

`scripts/check_zero_leak.py` scannt (default `docs/qa/`, mit `--mode tree` den gesamten Working Tree) auf:

- Secrets/Token (GitHub, AWS, Google, Slack, OpenAI/Anthropic, private Key-Blöcke)
- Verbotene Dateinamen (`.env`, KI-Agent-Konfigurationsdatei, \`claude.local.md\`, `.clauderc`, `.cursorrules`, `.windsurfrules`, `.aider.*`, SSH-Keys)
- Verbotene Key-/Zertifikat-Endungen (`.pem`, `.key`, `.p12`, `.pfx`)
- Absolute lokale Pfade (Windows `C:\Users\`, Laufwerk `G:\`, Linux `/home/`, macOS `/Users/`)
- Private RFC1918-IPs (ausser erlaubte Beispiel-IPs)
- `Co-Authored-By`-Trailer, KI-Agent-Konfigurationsdatei
- Öffentliche interne Hostnamen (interne Cloud-Domains der ralle1976-Infrastruktur)

**Ausführung (Stage 6):**

```
$ python scripts/check_zero_leak.py --mode tree --fail-on-findings
Zero-leak scan PASSED: 0 findings across 258 file(s) (mode=tree).
```

258 Dateien = 257 bestehende + neu angelegte `scripts/check_zero_leak.py`. `docs/qa/AUDIT_PROTOCOL.md` enthielt keine Leaks.

---

## Offen / Empfehlung fuer den Maintainer

- Echter Desktop/Smartphone-Light/Dark-Run der AutoIt UDF auf Windows nachholen (keine Umgebung auf diesem Node).
- Viewport-Meta in `SQLiteManager/ui/template.html` ergaenzen (Issue angelegt).
- Wiki-Backlinks (`*.md`, `blob/main/`) in `docs/wiki/` bereinigen oder eine Sync-Quelle entscheiden (Issue angelegt; verknüpft mit #11).

---

**Ende des Audits.** Alle bestätigten Befunde sind als GitHub-Issues dokumentiert; der Audit selbst wurde nicht blockiert.
