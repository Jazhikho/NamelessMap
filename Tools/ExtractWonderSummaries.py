"""One-off helper: draft tile summaries from wonder event prose."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "Scripts" / "Content" / "Events"
FILES = [
    "ExpeditionEventsRevealWonder.gd",
    "ExpeditionEventsHqWonder.gd",
    "ExpeditionEventsIdleWonder.gd",
    "ExpeditionEventsTransitWonder.gd",
]
MAX_LEN = 118
PAT_ID = re.compile(r'"id": "([^"]+)"')
PAT_TEXT = re.compile(r'"text": "([^"]+)"')
PAT_NAMED = re.compile(
    r"(?:is )?named ([A-Z][A-Za-z0-9 \-']+?)(?: and|,|\.)|names the feature ([A-Z][A-Za-z0-9 \-']+?)(?: and|,|\.)"
)


def summarize(event_id: str, body: str) -> str:
    named = PAT_NAMED.search(body)
    if named:
        feature = named.group(1) or named.group(2)
        feature = feature.strip()
        return f"{feature} — a living wonder charted at this tile."
    first = body.split(". ")[0].strip()
    if not first.endswith("."):
        first += "."
    if len(first) <= MAX_LEN:
        return first
    trimmed = first[: MAX_LEN - 1]
    last_space = trimmed.rfind(" ")
    if last_space > 40:
        trimmed = trimmed[:last_space]
    return trimmed + "…"


def main() -> None:
    entries: list[tuple[str, str]] = []
    for filename in FILES:
        text = (ROOT / filename).read_text(encoding="utf-8")
        ids = PAT_ID.findall(text)
        bodies = PAT_TEXT.findall(text)
        for event_id, body in zip(ids, bodies):
            entries.append((event_id, summarize(event_id, body)))
    out = ROOT / "ExpeditionWonderSummaries.gd"
    lines = [
        "class_name ExpeditionWonderSummaries",
        "extends RefCounted",
        "",
        "",
        "## Tile-hover summaries for living-wonder events (full prose stays in the journal).",
        "## Returns: Summary string for an event id, or empty when unknown.",
        "static func summary_for_id(event_id: String) -> String:",
        '\treturn _SUMMARIES.get(event_id, "")',
        "",
        "",
        "const _SUMMARIES: Dictionary = {",
    ]
    for event_id, summary in entries:
        escaped = summary.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'\t"{event_id}": "{escaped}",')
    lines.append("}")
    lines.append("")
    out.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {len(entries)} summaries to {out}")


if __name__ == "__main__":
    main()
