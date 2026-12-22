#!/usr/bin/env python3
"""Regenerate the OpenRouter routing ignore lists that cap cache-read price.

OpenRouter's `provider.max_price` accepts only `prompt`, `completion`,
`request` and `image` -- there is no cache-read key. Cached prompt reads are
billed as their own SKU (`input_cache_read`), so the only way to keep them at
or below a ceiling is to route around the endpoints priced above it.

This script pulls the live endpoint list for each model in `MODELS`, finds
every endpoint whose cache-read price exceeds `THRESHOLD`, and reduces them to
the shortest set of provider slugs that covers them. Slugs are only collapsed
when *every* endpoint they match is over budget, so cheap siblings stay
routable (e.g. `relace/prime` is ignored but `relace/fp4` is kept).

The result is written into Pi's `models.json` in place: for each model only
`providers.openrouter.models[id == "<model>:floor"].compat.openRouterRouting.ignore`
is rewritten, leaving everything else untouched.

Pi's `models.json` has no include/`$ref` mechanism for nested values (only
`apiKey` and `headers` accept `!command`), so the list cannot live in a
separate file that Pi loads. This script is the single writer: run it, commit
`models.json`.

Run it with no arguments:  ./openrouter_cache_ignore.py

Prices are USD per 1M tokens. `input_cache_read` is taken straight from the
API; provider `discount` fields are ignored, which only makes the result
stricter (safe when the goal is a hard ceiling).
"""

from __future__ import annotations

import json
import sys
import urllib.parse
import urllib.request
from pathlib import Path

# --- knobs ----------------------------------------------------------------

MODELS = [
    "deepseek/deepseek-v4.1-flash-1017",
    "deepseek/deepseek-v4.1-flash-1214",
]

# Max cache-read price in $/M tokens, inclusive.
THRESHOLD = 0.006

CONFIG = Path.home() / ".pi" / "agent" / "models.json"

# --- knobs ----------------------------------------------------------------

API = "https://openrouter.ai/api/v1/models/{model}/endpoints"


def fetch_endpoints(model: str, timeout: float = 30.0) -> list[dict]:
    url = API.format(model=urllib.parse.quote(model, safe="/"))
    req = urllib.request.Request(url, headers={"User-Agent": "cache-ignore/1.0"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        payload = json.load(resp)
    endpoints = payload.get("data", {}).get("endpoints", [])
    if not endpoints:
        raise RuntimeError(f"no endpoints returned for {model!r}")
    return endpoints


def collect(endpoints: list[dict]) -> list[tuple[str, float]]:
    """(tag, cache-read $/M) for every endpoint that prices cache reads."""
    rows: list[tuple[str, float]] = []
    for ep in endpoints:
        tag = ep.get("tag")
        raw = ep.get("pricing", {}).get("input_cache_read")
        if not tag or raw in (None, ""):
            continue
        rows.append((tag, float(raw) * 1_000_000))
    return rows


def covering_slug(tag: str, tags: set[str], offending: set[str]) -> str:
    """Shortest slug that matches only over-budget endpoints."""
    parts = tag.split("/")
    for n in range(1, len(parts) + 1):
        prefix = "/".join(parts[:n])
        matched = {t for t in tags if t == prefix or t.startswith(prefix + "/")}
        if matched and matched <= offending:
            return prefix
    return tag


def build_ignore(rows: list[tuple[str, float]], threshold: float) -> list[str]:
    tags = {tag for tag, _ in rows}
    offending = {tag for tag, price in rows if price > threshold}
    slugs = {covering_slug(tag, tags, offending) for tag in offending}
    # Drop slugs already covered by a shorter selected slug.
    return sorted(s for s in slugs if not any(s != o and s.startswith(o + "/") for o in slugs))


def floor_id(model: str) -> str:
    """Pi model ID of the `:floor` variant: `vendor/slug` -> `vendor/slug:floor`."""
    return f"{model}:floor"


def main() -> int:
    try:
        data = json.loads(CONFIG.read_text())
    except OSError as exc:
        raise SystemExit(f"cannot read {CONFIG}: {exc}")
    except json.JSONDecodeError as exc:
        raise SystemExit(f"{CONFIG} is not valid JSON: {exc}")

    try:
        entries = {m["id"]: m for m in data["providers"]["openrouter"]["models"]}
    except (KeyError, TypeError):
        raise SystemExit(f"{CONFIG} has no providers.openrouter.models array")

    changed_any = False
    failed = False
    for model in MODELS:
        key = floor_id(model)
        try:
            rows = collect(fetch_endpoints(model))
            if not rows:
                raise RuntimeError(f"{model} exposes no input_cache_read pricing")

            offending = sorted((r for r in rows if r[1] > THRESHOLD), key=lambda r: (-r[1], r[0]))
            ignore = build_ignore(rows, THRESHOLD)

            entry = entries.get(key)
            if entry is None:
                raise RuntimeError(
                    f'no model entry "{key}" -- add the floor variant to {CONFIG} first'
                )
            routing = entry.setdefault("compat", {}).setdefault("openRouterRouting", {})
            changed = routing.get("ignore") != ignore
            if changed:
                routing["ignore"] = ignore

            print(
                f"{model}: {len(rows)} priced, {len(offending)} over ${THRESHOLD:g}/M "
                f"-> {len(ignore)} slug(s)"
            )
            for tag, price in offending:
                print(f"  ${price:<8.4f} {tag}")
            print(f"  {key}: {'rewritten' if changed else 'unchanged'}")
            changed_any = changed_any or changed
        except Exception as exc:  # keep going; one bad model must not block the rest
            print(f"{model}: FAILED -- {exc}", file=sys.stderr)
            failed = True

    if changed_any:
        try:
            CONFIG.write_text(json.dumps(data, indent=2) + "\n")
        except OSError as exc:
            raise SystemExit(f"cannot write {CONFIG}: {exc}")
        print(f"wrote {CONFIG}")
    else:
        print(f"{CONFIG} already up to date")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
