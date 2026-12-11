"""Merge and verify downloaded bilibili research video parts for《星落》.

Each series directory (one per BV id) holds per-part triplets downloaded by
yt-dlp: ``Pnn.f<video-format>.mp4`` (video only), ``Pnn.f<audio-format>.m4a``
(audio only) and ``Pnn.info.json`` (metadata). This module pairs them, remuxes
each pair into ``Pnn.merged.mp4`` with stream copy (no re-encode, never
overwriting an existing target), then verifies every merged file by parsing
``ffmpeg -i`` output: container duration must match info.json within a
tolerance and both a video and an audio stream must be present. Success is
never claimed from exit codes alone; ``manifest.json`` records hashes, byte
counts, durations and tool versions for every file.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import subprocess
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path

DEFAULT_FFMPEG = r"E:\FallStar\XL\xl_updata_tool\tools\SpineViewer\ffmpeg.exe"
DEFAULT_ROOT = Path("resources/research-videos")
YTDLP_VERSION = "2026.11.23"
YTDLP_WHEEL_SHA256 = "e9188e0c559905f7ee05acc1ba0b6fb3f310e7565bf6dea5f62b5300e0775e35"
EXPECTED_PARTS = {"BV1xi421h7xX": 3, "BV1fb421J7jG": 12}
DURATION_TOLERANCE = 2.0
MERGED_SIZE_RATIO = (0.9, 1.1)

PART_VIDEO_RE = re.compile(r"^(P\d+)\.f(\d+)\.mp4$")
PART_AUDIO_RE = re.compile(r"^(P\d+)\.f(\d+)\.m4a$")
DURATION_RE = re.compile(r"Duration:\s*(\d+):(\d+):(\d+(?:\.\d+)?)")
STREAM_RE = re.compile(r"Stream\s+#\d+:\d+.*?;\s*(Video|Audio):|Stream\s+#\d+:\d+.*?:\s*(Video|Audio):")


class ResearchVideoError(RuntimeError):
    pass


@dataclass(frozen=True)
class MediaInfo:
    duration_seconds: float | None
    has_video: bool
    has_audio: bool


@dataclass(frozen=True)
class PartFiles:
    part: str
    video: Path
    audio: Path
    info: Path
    merged: Path
    expected_duration: float
    title: str
    webpage_url: str
    uploader: str


def find_audio_for(video: Path) -> Path:
    video = Path(video)
    match = PART_VIDEO_RE.match(video.name)
    if not match:
        raise ResearchVideoError(f"not a part video file: {video.name}")
    # Replace only the final suffix; stripping twice would also drop the
    # format id (P01.f100023 -> P01.m4a) and never match the real audio.
    candidate = video.with_suffix(".m4a")
    if candidate.is_file() and PART_AUDIO_RE.match(candidate.name):
        return candidate
    # yt-dlp gives the audio its own format id (e.g. f30280) which differs
    # from the video format id, so fall back to matching by part prefix.
    part = match.group(1)
    matches = sorted(
        p for p in video.parent.glob(f"{part}.f*.m4a") if PART_AUDIO_RE.match(p.name)
    )
    if len(matches) == 1:
        return matches[0]
    if not matches:
        raise ResearchVideoError(f"no audio (.m4a) found for {video.name} in {video.parent}")
    raise ResearchVideoError(
        f"ambiguous audio for {video.name}: {[m.name for m in matches]}"
    )


def load_part(directory: Path, part: str, video: Path | None = None) -> PartFiles:
    directory = Path(directory)
    if video is None:
        matches = [
            p for p in directory.glob(f"{part}.f*.mp4") if PART_VIDEO_RE.match(p.name)
        ]
        if len(matches) != 1:
            raise ResearchVideoError(
                f"expected exactly one video for {part} in {directory}, found {len(matches)}"
            )
        video = matches[0]
    audio = find_audio_for(video)
    info_path = directory / f"{part}.info.json"
    if not info_path.is_file():
        raise ResearchVideoError(f"missing info.json for {part} in {directory}")
    data = json.loads(info_path.read_text(encoding="utf-8"))
    duration = data.get("duration")
    if duration is None:
        raise ResearchVideoError(f"missing duration in {info_path}")
    return PartFiles(
        part=part,
        video=video,
        audio=audio,
        info=info_path,
        merged=directory / f"{part}.merged.mp4",
        expected_duration=float(duration),
        title=str(data.get("title") or ""),
        webpage_url=str(data.get("webpage_url") or ""),
        uploader=str(data.get("uploader") or ""),
    )


def scan_series(directory: Path, expected_count: int | None = None) -> list[PartFiles]:
    directory = Path(directory)
    if not directory.is_dir():
        raise ResearchVideoError(f"series directory not found: {directory}")
    videos: dict[str, Path] = {}
    for candidate in sorted(directory.glob("P*.f*.mp4")):
        match = PART_VIDEO_RE.match(candidate.name)
        if not match:
            continue
        part = match.group(1)
        if part in videos:
            raise ResearchVideoError(
                f"duplicate video formats for {part} in {directory}: "
                f"{videos[part].name}, {candidate.name}"
            )
        videos[part] = candidate
    if not videos:
        raise ResearchVideoError(f"no video parts found in {directory}")
    ordered = sorted(videos)
    if expected_count is not None and len(ordered) != expected_count:
        raise ResearchVideoError(
            f"{directory.name}: expected {expected_count} parts, found {len(ordered)}"
        )
    return [load_part(directory, part, videos[part]) for part in ordered]


def parse_ffmpeg_info(text: str) -> MediaInfo:
    duration = None
    match = DURATION_RE.search(text)
    if match:
        hours, minutes, seconds = int(match.group(1)), int(match.group(2)), float(match.group(3))
        duration = hours * 3600 + minutes * 60 + seconds
    kinds = {a or b for a, b in STREAM_RE.findall(text)}
    return MediaInfo(
        duration_seconds=duration,
        has_video="Video" in kinds,
        has_audio="Audio" in kinds,
    )


def probe_media(path: Path, ffmpeg: str = DEFAULT_FFMPEG, runner=None) -> MediaInfo:
    run = runner or subprocess.run
    path = Path(path)
    if not path.is_file():
        raise ResearchVideoError(f"cannot probe missing file: {path}")
    completed = run(
        [str(ffmpeg), "-hide_banner", "-nostdin", "-i", str(path)],
        capture_output=True,
        text=True,
    )
    # ffmpeg -i without an output file exits non-zero by design; only the
    # parsed stderr matters.
    info = parse_ffmpeg_info(completed.stderr or "")
    if info.duration_seconds is None and not (info.has_video or info.has_audio):
        raise ResearchVideoError(f"could not parse ffmpeg -i output for {path}")
    return info


def merge_part(part: PartFiles, ffmpeg: str = DEFAULT_FFMPEG, runner=None) -> Path:
    run = runner or subprocess.run
    if part.merged.exists():
        return part.merged
    command = [
        str(ffmpeg),
        "-hide_banner",
        "-nostdin",
        "-n",
        "-i",
        str(part.video),
        "-i",
        str(part.audio),
        "-map",
        "0:v:0",
        "-map",
        "1:a:0",
        "-c",
        "copy",
        str(part.merged),
    ]
    completed = run(command, capture_output=True, text=True)
    if completed.returncode != 0:
        if part.merged.exists():
            part.merged.unlink()
        raise ResearchVideoError(
            f"ffmpeg merge failed for {part.part}: exit {completed.returncode}\n"
            f"{(completed.stderr or '')[-500:]}"
        )
    if not part.merged.is_file() or part.merged.stat().st_size == 0:
        raise ResearchVideoError(f"ffmpeg merge produced no output for {part.part}")
    expected = part.video.stat().st_size + part.audio.stat().st_size
    actual = part.merged.stat().st_size
    low, high = MERGED_SIZE_RATIO
    if not expected * low <= actual <= expected * high:
        part.merged.unlink()
        raise ResearchVideoError(
            f"merged size {actual} bytes inconsistent with inputs {expected} bytes for {part.part}"
        )
    return part.merged


def verify_part(
    part: PartFiles,
    ffmpeg: str = DEFAULT_FFMPEG,
    runner=None,
    tolerance: float = DURATION_TOLERANCE,
) -> dict:
    info = probe_media(part.merged, ffmpeg=ffmpeg, runner=runner)
    duration_ok = (
        info.duration_seconds is not None
        and abs(info.duration_seconds - part.expected_duration) <= tolerance
    )
    streams_ok = info.has_video and info.has_audio
    return {
        "part": part.part,
        "ok": bool(duration_ok and streams_ok),
        "duration_expected": part.expected_duration,
        "duration_actual": info.duration_seconds,
        "duration_ok": bool(duration_ok),
        "has_video": info.has_video,
        "has_audio": info.has_audio,
        "streams_ok": bool(streams_ok),
        "tolerance": tolerance,
    }


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def ffmpeg_version(ffmpeg: str = DEFAULT_FFMPEG, runner=None) -> str:
    run = runner or subprocess.run
    completed = run([str(ffmpeg), "-version"], capture_output=True, text=True)
    lines = (completed.stdout or "").splitlines()
    return lines[0].strip() if lines else "unknown"


def _file_entry(root: Path, path: Path) -> dict:
    return {
        "path": path.relative_to(root).as_posix(),
        "bytes": path.stat().st_size,
        "sha256": sha256_file(path),
    }


def build_manifest(
    root: Path,
    ffmpeg: str = DEFAULT_FFMPEG,
    runner=None,
    expected_parts: dict[str, int] | None = None,
    tolerance: float = DURATION_TOLERANCE,
) -> dict:
    run = runner or subprocess.run
    root = Path(root)
    expected = dict(expected_parts or EXPECTED_PARTS)
    sources = []
    all_ok = True
    parts_total = 0
    for bvid, count in expected.items():
        directory = root / bvid
        parts = scan_series(directory, expected_count=count)
        entries = []
        for part in parts:
            preexisting = part.merged.is_file()
            merge_part(part, ffmpeg=ffmpeg, runner=run)
            checks = verify_part(part, ffmpeg=ffmpeg, runner=run, tolerance=tolerance)
            all_ok = all_ok and checks["ok"]
            parts_total += 1
            entries.append(
                {
                    "part": part.part,
                    "title": part.title,
                    "url": part.webpage_url,
                    "duration_info": part.expected_duration,
                    "duration_merged": checks["duration_actual"],
                    "merged_preexisting": preexisting,
                    "files": {
                        "video": _file_entry(root, part.video),
                        "audio": _file_entry(root, part.audio),
                        "info": _file_entry(root, part.info),
                        "merged": _file_entry(root, part.merged),
                    },
                    "checks": checks,
                }
            )
        sources.append(
            {
                "bvid": bvid,
                "url": f"https://www.bilibili.com/video/{bvid}",
                "uploader": parts[0].uploader if parts else "",
                "parts_expected": count,
                "parts_found": len(parts),
                "parts": entries,
            }
        )
    manifest = {
        "generated_by": "tools/research_videos.py",
        "generated_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "tools": {
            "ffmpeg": ffmpeg_version(ffmpeg=ffmpeg, runner=run),
            "ffmpeg_path": str(ffmpeg),
            "yt_dlp_version": YTDLP_VERSION,
            "yt_dlp_wheel_sha256": YTDLP_WHEEL_SHA256,
        },
        "duration_tolerance_seconds": tolerance,
        "sources": sources,
        "parts_total": parts_total,
        "complete": bool(all_ok and parts_total == sum(expected.values())),
    }
    (root / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    return manifest


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=str(DEFAULT_ROOT))
    parser.add_argument("--ffmpeg", default=DEFAULT_FFMPEG)
    parser.add_argument("--tolerance", type=float, default=DURATION_TOLERANCE)
    args = parser.parse_args(argv)
    manifest = build_manifest(args.root, ffmpeg=args.ffmpeg, tolerance=args.tolerance)
    parts = [p for s in manifest["sources"] for p in s["parts"]]
    verified = sum(1 for p in parts if p["checks"]["ok"])
    merged_now = sum(1 for p in parts if not p["merged_preexisting"])
    print(f"parts verified: {verified}/{manifest['parts_total']}")
    print(f"merged this run: {merged_now}")
    print(f"complete: {manifest['complete']}")
    print(f"manifest: {Path(args.root) / 'manifest.json'}")
    return 0 if manifest["complete"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
