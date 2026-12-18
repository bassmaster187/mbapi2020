# AGENTS.md — mbapi2020 Fork (Standalone für Teslalogger)

Dieses Repository ist ein Fork von **ReneNulschDE/mbapi2020** (eine
Home-Assistant-Custom-Integration für Mercedes-Benz-Fahrzeuge). Der Fork nutzt
die Integration **ohne Home Assistant** und schreibt Fahrzeugsignale als JSON
pro VIN für **Teslalogger**.

Remotes: `origin` = eigener Fork (bassmaster187), `upstream` =
ReneNulschDE/mbapi2020. Branch: `master`.

## Regeln für Agents – Verhalten (gelten absolut)

- **Niemals selbst `git commit` ausführen.** Änderungen nur als Dateien
  schreiben; den Commit macht der Nutzer selbst.
- **Niemals `git push` ausführen.**
- Ebenso keine destruktiven/ändernden Git-Aktionen (`reset`, `rebase`,
  `checkout --`, `restore`, `clean`, Branch-/Tag-/Remote-Änderungen) ohne
  ausdrückliche Einzel-Aufforderung des Nutzers in genau diesem Fall.
- Der Nutzer entscheidet, was und wann committed/gepusht wird.

## wichtigste Regel

**Dateien unter `custom_components/` niemals ändern.** Sie sind Upstream-Code
und bleiben bewusst zu 0 % modifiziert, damit `git merge upstream/master`
konfliktfrei bleibt. Die gesamte Fork-Ebene liegt in `standalone/` (dazu
`Dockerfile`, `AGENTS.md`, `standalone/README.md`). Upstream-Code wird nur
*importiert*.

Das Upstream-`README.md` und `CLAUDE.md` ebenfalls nicht editieren — beides
Upstream-Dateien (Konflikt bei jedem Merge). Fork-Dokumentation gehört nach
`standalone/README.md`.

## Upstream aktualisieren

```bash
git fetch upstream
git merge upstream/master
python standalone/selftest.py
```

Der Selftest ist das Sicherheitsnetz nach jedem Merge: Führt der Maintainer neue
`homeassistant.*`-Importe ein, schlägt `selftest.py` mit einem konkreten
ImportError fehl. Dann den fehlenden Namen minimal in `standalone/ha_shim/`
nachbauen — nicht den Upstream-Code anpassen.

## Fork-Architektur (`standalone/`)

- `ha_shim/homeassistant/` — minimales Fake-Paket. Stellt genau die Namen bereit,
  die `client.py`/`oauth.py`/`websocket.py`/`repairs.py` importieren oder zur
  Laufzeit nutzen (`HomeAssistant` mit `config.path`/`async_create_task`/
  `async_add_executor_job`/`bus`, `ConfigEntry` mit Token-Persistenz via
  `hass.config_entries.async_update_entry`, aiohttp-Session-Factory, Timer,
  Enums, `DataUpdateCoordinator`/`CoordinatorEntity`-Basisklassen, Issue-Registry
  als No-Op). `async_add_executor_job` muss wie HA **sofort schedulen und einen
  Future zurückgeben** — Upstream ruft es teils ohne `await` auf.
- `main.py` — Einstiegspunkt. Nachbau von `async_setup_entry`: Login (Token aus
  `mbapi_data/config_entry.json`, sonst `oauth.async_login_new`), Fahrzeugliste
  laden und über Upstream-`_setup_car` registrieren, dann WebSocket-Push
  (`attempt_connect`) + REST-Polling (`update_poll_states`), ohne jemals
  Entities/Plattformen zu erzeugen.
- `json_writer.py` — `JsonSignalWriter`; hängt sich an `Car.add_update_listener`,
  serialisiert die `CarAttribute`-Signale und merged pro VIN-Datei.
- `selftest.py` — Offline-Test (netto, ohne Mercedes-Account): Imports,
  Client-Aufbau, Merge-Semantik.

## Anforderungen (nicht verletzen)

1. Keine Daten an Home Assistant senden; keine Entities/Plattformen anlegen.
2. Keine Home-Assistant-Abhängigkeit (nur `ha_shim`).
3. JSON-Merge: **alte Signale bleiben erhalten, neue überschreiben.** Fehlendes
   Signal im neuen Update behält den gespeicherten Wert (auch über Neustarts);
   mit `keep_valid_on_error` (Standard an) überschreibt ein
   Nicht-`VALID`-Messwert keinen gespeicherten `VALID`-Wert.
4. Mergebarkeit vom Maintainer hat Vorrang (s. wichtigste Regel).

## Bewusste Datenentscheidung

Mercedes-Rohwerte werden absichtlich nicht umgewandelt: `unit` sind Rohtokens
(`KILOMETERS`, `PERCENT`), Latitude/Longitude kommen als String mit Komma.
**Nicht ungefragt normalisieren** — eine Umrechnung (`km`/`%`, Komma→Punkt) nur
als opt-in Schalter im Fork-Layer und nur nach Rückfrage.

## Ausführen & Testen

```bash
pip install -r standalone/requirements.txt
python standalone/selftest.py                              # vor jedem Commit/merge
python standalone/main.py --config standalone/config.yaml  # Live-Sammlung
```

Ein Dev-venv lag unter `$LOCALAPPDATA\Temp\opencode\mbapi-venv` (Python 3.14).
Ruff nutzt die Repo-Konfiguration (line-length 120); `standalone/*.py` trägt
bewusste `# ruff: noqa`-Kopfzeilen (INP001/PLC0415/T201), weil es ein
Skript-Baum ohne Paket ist und das Shim-Path-Setup vor den Upstream-Importen
liegen muss.

## Sicherheit

- `standalone/config.yaml` enthält Zugangsdaten und ist git-ignoriert
  (ebenso `mbapi_data/`, `mbapi_out/`, `*.log`, `*.tmp`). **Niemals** Passwörter,
  Tokens oder JSON-Daten committen; vor `git add` stets `git status` prüfen.
- Der Standalone-Lauf ist **read-only** (nur Telemetrie); es werden keine
  Fahrzeugkommandos (Sperren, Laden …) gesendet.

## Stil

Code, Docstrings und Kommentare: Englisch (wie Upstream). Fork-Dokumentation
(`AGENTS.md`, `standalone/README.md`): Deutsch.
