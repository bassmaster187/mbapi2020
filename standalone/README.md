# mbapi2020 standalone (fork layer for Teslalogger)

This folder runs the upstream mbapi2020 integration **without Home Assistant**
and writes all vehicle signals as JSON files instead.

## Merge principle (important)

No file inside `custom_components/` is ever modified. Everything this fork adds
lives here (plus `Dockerfile`), and the upstream code is only *imported* —
`ha_shim/` provides the handful of `homeassistant.*` names that `client.py`,
`oauth.py` etc. import at runtime. Updating upstream is therefore conflict-free:

```bash
git fetch upstream
git merge upstream/master      # custom_components/ is untouched on our side
python standalone/selftest.py  # catches upstream changes to the client API
```

If upstream introduces new `homeassistant.*` imports, the selftest fails with a
concrete ImportError — just add the missing name to the shim.

## What it does

1. Logs in at Mercedes ME (`async_login_new`) — the token is cached in
   `mbapi_data/config_entry.json` and refreshed automatically.
2. Connects the Mercedes websocket (push) exactly like the HA integration does.
3. After every push (car `publish_updates`) the affected VIN is marked dirty.
4. Every `write_interval` seconds all dirty cars are merged into
   `mbapi_out/<VIN>.json`.

## Merge semantics of the JSON files

- Signals are keyed `component.attribute` (e.g. `odometer.odo`) with
  `value`, `unit`, `retrievalstatus`, `timestamp`.
- The existing file is read and merged: signals that were not sent again keep
  their previous value (an unchanged km stand is never lost — across restarts too).
- Fresh values overwrite stored ones.
- `keep_valid_on_error: true` (default): a new reading whose retrievalstatus is
  not `VALID` does not replace a stored `VALID` value.

## Run

```bash
cp standalone/config.example.yaml standalone/config.yaml   # fill in credentials
pip install -r standalone/requirements.txt
python standalone/selftest.py        # offline sanity check
python standalone/main.py --config standalone/config.yaml
```

Or with Docker (image builds from the repo root):

```bash
docker build -t mbapi-standalone .
docker run -d --name mbapi \
  -v $(pwd)/standalone/config.yaml:/app/standalone/config.yaml:ro \
  -v mbapi_data:/app/standalone/mbapi_data \
  -v mbapi_out:/data/mbapi_out \
  mbapi-standalone
```

Point Teslalogger at the `mbapi_out` directory (shared volume / Samba / MQTT
bridge as needed) — one JSON file per VIN.

## Files

| File | Purpose |
|------|---------|
| `ha_shim/` | minimal fake `homeassistant` package (imports + runtime helpers) |
| `main.py` | entry point; mirrors upstream `async_setup_entry` without entities |
| `json_writer.py` | `JsonSignalWriter`: serialize + merge per-VIN JSON files |
| `selftest.py` | offline test: imports, client construction, merge semantics |
| `config.example.yaml` | configuration template |
