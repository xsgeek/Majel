# Home Assistant config

A copy of the house's live Home Assistant automations, scripts and helpers, one file per item, so changes
can be tracked and reviewed. Only items that are enabled and turned on in HA are included.

```
home-assistant/
  export.py            pulls the live config from HA over SSH and refreshes this folder
  configuration.yaml   HA's configuration.yaml (shell_command and other YAML-only settings)
  automations/         one automation per file (a one-item list, keyed by entity_id)
  scripts/             one script per file (keyed by script id)
  helpers/             UI-created helpers (input_number, input_datetime, ...) written as YAML
```

## Refreshing

```powershell
python home-assistant/export.py
```

Needs SSH access to HA (host alias `ha-green` by default; pass `--host` for another). It removes files for
anything that was deleted, disabled or turned off in HA, so the folder always matches what's actually running.
Review the diff before committing.

## Using these files in HA

HA still loads `automations.yaml` and `scripts.yaml`, and edits made in the HA UI land there. This folder is a
copy, not the source HA reads. If HA is ever switched to load from folders instead, these layouts work as-is:

```yaml
automation: !include_dir_merge_list automations/
script: !include_dir_merge_named scripts/
```

The `helpers/` files are YAML versions of helpers created in the UI. Use them to recreate a helper, either in the
UI or under the matching YAML key. Don't load them alongside the existing UI helpers, or each one would exist twice.

## Privacy

This repo is public. Don't add IPs, hostnames, URLs, MACs or credentials here: use `!secret` and keep the real
values out of the repo. `export.py` won't copy `configuration.yaml` if it seems to contain a credential.
