"""Export active Home Assistant automations, scripts and helpers into this folder.

Pulls the live config from Home Assistant over SSH, splits it into one file per
item and skips anything that is disabled or turned off in HA. Re-run it any time
to refresh the copy in the repo; files for items that no longer exist (or were
turned off) are removed.

    python home-assistant/export.py            # uses the SSH host alias "ha-green"
    python home-assistant/export.py --host other-alias

Only the standard library is used. The text of each automation and script is
copied exactly as HA wrote it (no YAML re-formatting).
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent

# HA "storage" helpers (created in the UI) that are exported as YAML equivalents.
HELPER_DOMAINS = ["input_boolean", "input_button", "input_datetime", "input_number",
                  "input_select", "input_text", "counter", "timer"]


def ssh_read(host: str, path: str) -> str | None:
    result = subprocess.run(
        ["ssh", "-o", "BatchMode=yes", host, f"cat {path} 2>/dev/null"],
        capture_output=True, text=True, encoding="utf-8",
    )
    return result.stdout if result.returncode == 0 and result.stdout else None


def split_top_level(text: str, start: re.Pattern[str]) -> list[str]:
    """Split a YAML file into blocks that each begin at a line matching `start`."""
    blocks: list[list[str]] = []
    for line in text.splitlines():
        if start.match(line):
            blocks.append([line])
        elif blocks:
            blocks[-1].append(line)
    return ["\n".join(b).rstrip() + "\n" for b in blocks]


def slugify(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_") or "unnamed"


def write_dir(folder: Path, files: dict[str, str]) -> None:
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob("*.yaml"):
        if old.name not in files:
            old.unlink()
    for name, body in files.items():
        (folder / name).write_text(body, encoding="utf-8", newline="\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--host", default="ha-green", help="SSH host alias for Home Assistant")
    args = parser.parse_args()

    automations = ssh_read(args.host, "/config/automations.yaml")
    scripts = ssh_read(args.host, "/config/scripts.yaml")
    registry = ssh_read(args.host, "/config/.storage/core.entity_registry")
    restore = ssh_read(args.host, "/config/.storage/core.restore_state")
    if not (automations and scripts and registry and restore):
        print("Could not read the HA config over SSH.", file=sys.stderr)
        return 1

    entities = json.loads(registry)["data"]["entities"]
    by_unique = {(e["platform"], e["unique_id"]): e for e in entities}
    last_state = {s["state"]["entity_id"]: s["state"]["state"]
                  for s in json.loads(restore)["data"]}

    def active(platform: str, unique_id: str) -> tuple[bool, str | None]:
        entry = by_unique.get((platform, unique_id))
        if entry is None:
            return True, None
        if entry.get("disabled_by"):
            return False, entry["entity_id"]
        if platform == "automation" and last_state.get(entry["entity_id"]) == "off":
            return False, entry["entity_id"]
        return True, entry["entity_id"]

    skipped: list[str] = []

    # Automations: one list item per file, loadable with !include_dir_merge_list.
    auto_files: dict[str, str] = {}
    for block in split_top_level(automations, re.compile(r"^- ")):
        m = re.search(r"^- id: '?([^'\n]+)'?", block, re.M)
        alias = re.search(r"^  alias: (.+)$", block, re.M)
        uid = m.group(1) if m else ""
        ok, entity_id = active("automation", uid)
        name = (entity_id.split(".", 1)[1] if entity_id
                else slugify(alias.group(1) if alias else uid))
        if not ok:
            skipped.append(f"automation.{name}")
            continue
        auto_files[f"{name}.yaml"] = block

    # Scripts: one named entry per file, loadable with !include_dir_merge_named.
    script_files: dict[str, str] = {}
    for block in split_top_level(scripts, re.compile(r"^[A-Za-z0-9_]+:")):
        key = block.split(":", 1)[0]
        ok, _ = active("script", key)
        if not ok:
            skipped.append(f"script.{key}")
            continue
        script_files[f"{key}.yaml"] = block

    # UI helpers, written as their YAML equivalents (for reference/rebuild).
    helper_files: dict[str, str] = {}
    for domain in HELPER_DOMAINS:
        raw = ssh_read(args.host, f"/config/.storage/{domain}")
        if not raw:
            continue
        lines = [f"{domain}:"]
        for item in json.loads(raw)["data"]["items"]:
            ok, _ = active(domain, item["id"])
            if not ok:
                skipped.append(f"{domain}.{item['id']}")
                continue
            lines.append(f"  {item['id']}:")
            for k, v in item.items():
                if k != "id":
                    lines.append(f"    {k}: {json.dumps(v)}")
        if len(lines) > 1:
            helper_files[f"{domain}.yaml"] = "\n".join(lines) + "\n"

    # configuration.yaml holds shell_command and other YAML-only settings. It must
    # never hold real secrets (use !secret); refuse to copy it if it looks like it does.
    config = ssh_read(args.host, "/config/configuration.yaml")
    if config:
        if re.search(r"(password|token|api_key|secret)\s*:\s*(?!!secret)\S", config, re.I):
            print("configuration.yaml looks like it holds a credential; not copied.",
                  file=sys.stderr)
        else:
            (HERE / "configuration.yaml").write_text(config, encoding="utf-8", newline="\n")

    write_dir(HERE / "automations", auto_files)
    write_dir(HERE / "scripts", script_files)
    write_dir(HERE / "helpers", helper_files)

    print(f"automations: {len(auto_files)}  scripts: {len(script_files)}  "
          f"helper files: {len(helper_files)}")
    if skipped:
        print("skipped (disabled or off): " + ", ".join(skipped))
    return 0


if __name__ == "__main__":
    sys.exit(main())
