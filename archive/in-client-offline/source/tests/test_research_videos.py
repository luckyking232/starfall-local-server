import json
from pathlib import Path
from types import SimpleNamespace

import pytest

from tools.research_videos import (
    DURATION_TOLERANCE,
    MediaInfo,
    ResearchVideoError,
    build_manifest,
    find_audio_for,
    merge_part,
    parse_ffmpeg_info,
    probe_media,
    scan_series,
    verify_part,
)


def _write_part(
    directory,
    part,
    *,
    video_format="30032",
    audio_format="30280",
    duration=100.0,
    with_video=True,
    with_audio=True,
    with_info=True,
):
    directory.mkdir(parents=True, exist_ok=True)
    if with_video:
        (directory / f"{part}.f{video_format}.mp4").write_bytes(b"v" * 1000)
    if with_audio:
        (directory / f"{part}.f{audio_format}.m4a").write_bytes(b"a" * 500)
    if with_info:
        info = {
            "id": f"BVTTT_{part.lower()}",
            "title": f"title {part}",
            "duration": duration,
            "uploader": "uploader",
            "webpage_url": f"https://www.bilibili.com/video/BVTTT?p={part[1:]}",
        }
        (directory / f"{part}.info.json").write_text(
            json.dumps(info, ensure_ascii=False), encoding="utf-8"
        )


def _probe_text(duration_seconds, has_video=True, has_audio=True):
    total = duration_seconds
    hours = int(total // 3600)
    minutes = int((total % 3600) // 60)
    seconds = total % 60
    lines = [
        "Input #0, mov,mp4,m4a,3gp,3g2,mj2, from 'sample':",
        "  Metadata:",
        "    major_brand     : isom",
        f"  Duration: {hours:02d}:{minutes:02d}:{seconds:05.2f}, start: 0.000000, bitrate: 1000 kb/s",
    ]
    if has_video:
        lines.append(
            "  Stream #0:0[0x1](und): Video: av1 (av01 / 0x31307661), yuv420p10le, 852x480, 30 fps, 30 tbr, 15360 tbn (default)"
        )
    if has_audio:
        lines.append(
            "  Stream #0:1[0x2](und): Audio: aac (LC) (mp4a / 0x6134706D), 44100 Hz, stereo, fltp, 128 kb/s (default)"
        )
    return "\n".join(lines) + "\n"


class FakeRunner:
    """Mimics subprocess.run for ffmpeg probe/merge/version calls."""

    def __init__(self, probe_map=None, merge_ok=True, write_output=True):
        self.commands = []
        self.probe_map = probe_map or {}
        self.merge_ok = merge_ok
        self.write_output = write_output

    def __call__(self, argv, capture_output=True, text=True):
        argv = [str(a) for a in argv]
        self.commands.append(argv)
        if argv[1] == "-version":
            return SimpleNamespace(
                returncode=0, stdout="ffmpeg version 2026-test-build\n", stderr=""
            )
        inputs = [argv[i + 1] for i, a in enumerate(argv) if a == "-i"]
        if len(inputs) == 1:
            probed = Path(inputs[0])
            duration, has_video, has_audio = self.probe_map.get(
                str(probed), self.probe_map.get(probed.name, (100.0, True, True))
            )
            stderr = _probe_text(duration, has_video, has_audio)
            # ffmpeg -i without an output file exits non-zero; callers must not
            # treat that as failure.
            return SimpleNamespace(returncode=1, stdout="", stderr=stderr)
        if not self.merge_ok:
            return SimpleNamespace(returncode=1, stdout="", stderr="merge failed")
        output = Path(argv[-1])
        if self.write_output:
            output.write_bytes(b"".join(Path(p).read_bytes() for p in inputs))
        return SimpleNamespace(returncode=0, stdout="", stderr="")


def _make_part(tmp_path, part="P01", **kwargs):
    directory = tmp_path / "series"
    _write_part(directory, part, **kwargs)
    return scan_series(directory)[0]


def test_find_audio_uses_single_suffix_swap_when_format_matches(tmp_path):
    _write_part(tmp_path, "P01", video_format="30280", audio_format="30280")
    video = tmp_path / "P01.f30280.mp4"

    result = find_audio_for(video)

    assert result == video.with_suffix(".m4a")
    assert result.name == "P01.f30280.m4a"


def test_find_audio_matches_part_prefix_when_audio_format_differs(tmp_path):
    # Regression: video.with_suffix('').with_suffix('.m4a') produced P01.m4a and
    # lost the format id; the real audio keeps its own format id (f30280).
    _write_part(tmp_path, "P01", video_format="100023", audio_format="30280")
    video = tmp_path / "P01.f100023.mp4"

    result = find_audio_for(video)

    assert result.name == "P01.f30280.m4a"


def test_find_audio_raises_when_no_audio(tmp_path):
    _write_part(tmp_path, "P01", with_audio=False)

    with pytest.raises(ResearchVideoError):
        find_audio_for(tmp_path / "P01.f30032.mp4")


def test_find_audio_raises_when_audio_ambiguous(tmp_path):
    _write_part(tmp_path, "P01", audio_format="30280")
    (tmp_path / "P01.f30281.m4a").write_bytes(b"a" * 10)

    with pytest.raises(ResearchVideoError):
        find_audio_for(tmp_path / "P01.f30032.mp4")


def test_scan_series_returns_sorted_parts_with_metadata(tmp_path):
    directory = tmp_path / "series"
    for part in ("P03", "P01", "P02"):
        _write_part(directory, part, duration=float(part[1:]) * 100)

    parts = scan_series(directory, expected_count=3)

    assert [p.part for p in parts] == ["P01", "P02", "P03"]
    first = parts[0]
    assert first.video.name == "P01.f30032.mp4"
    assert first.audio.name == "P01.f30280.m4a"
    assert first.merged.name == "P01.merged.mp4"
    assert first.expected_duration == 100.0
    assert first.title == "title P01"
    assert first.uploader == "uploader"


def test_scan_series_rejects_wrong_part_count(tmp_path):
    directory = tmp_path / "series"
    _write_part(directory, "P01")
    _write_part(directory, "P02")

    with pytest.raises(ResearchVideoError, match="expected 3"):
        scan_series(directory, expected_count=3)


def test_scan_series_rejects_missing_info_json(tmp_path):
    directory = tmp_path / "series"
    _write_part(directory, "P01", with_info=False)

    with pytest.raises(ResearchVideoError, match="info"):
        scan_series(directory)


def test_scan_series_rejects_duplicate_video_formats(tmp_path):
    directory = tmp_path / "series"
    _write_part(directory, "P01", video_format="30032")
    (directory / "P01.f30033.mp4").write_bytes(b"v" * 10)

    with pytest.raises(ResearchVideoError, match="duplicate"):
        scan_series(directory)


def test_scan_series_ignores_merged_and_playlist_files(tmp_path):
    directory = tmp_path / "series"
    _write_part(directory, "P01")
    (directory / "P00.info.json").write_text("{}", encoding="utf-8")
    (directory / "P01.merged.mp4").write_bytes(b"m" * 1500)

    parts = scan_series(directory, expected_count=1)

    assert [p.part for p in parts] == ["P01"]


def test_parse_ffmpeg_info_reads_duration_and_streams():
    info = parse_ffmpeg_info(_probe_text(12615.25))

    assert info.duration_seconds == pytest.approx(12615.25, abs=0.01)
    assert info.has_video
    assert info.has_audio


def test_parse_ffmpeg_info_reports_missing_audio_stream():
    info = parse_ffmpeg_info(_probe_text(100.0, has_audio=False))

    assert info.has_video
    assert not info.has_audio


def test_parse_ffmpeg_info_without_duration_returns_none():
    info = parse_ffmpeg_info("Input #0, mp4, from 'x':\n  Stream #0:0: Video: av1\n")

    assert info.duration_seconds is None
    assert info.has_video
    assert not info.has_audio


def test_probe_media_tolerates_ffmpeg_i_nonzero_exit(tmp_path):
    target = tmp_path / "P01.merged.mp4"
    target.write_bytes(b"m" * 10)
    runner = FakeRunner(probe_map={target.name: (100.0, True, True)})

    info = probe_media(target, ffmpeg="ffmpeg", runner=runner)

    assert isinstance(info, MediaInfo)
    assert info.duration_seconds == pytest.approx(100.0)
    assert runner.commands[0][1:] == ["-hide_banner", "-nostdin", "-i", str(target)]


def test_probe_media_raises_when_output_unparseable(tmp_path):
    target = tmp_path / "broken.mp4"
    target.write_bytes(b"m" * 10)
    runner = FakeRunner(probe_map={target.name: (None, False, False)})

    def broken_runner(argv, capture_output=True, text=True):
        return SimpleNamespace(returncode=1, stdout="", stderr="moov atom not found")

    with pytest.raises(ResearchVideoError):
        probe_media(target, ffmpeg="ffmpeg", runner=broken_runner)


def test_merge_part_uses_stream_copy_and_never_overwrites(tmp_path):
    part = _make_part(tmp_path)
    runner = FakeRunner()

    merged = merge_part(part, ffmpeg="ffmpeg", runner=runner)

    assert merged == part.merged
    (command,) = runner.commands
    assert command[1:3] == ["-hide_banner", "-nostdin"]
    assert "-n" in command
    assert "-y" not in command
    map_idx = [i for i, a in enumerate(command) if a == "-map"]
    assert [command[i + 1] for i in map_idx] == ["0:v:0", "1:a:0"]
    copy_idx = command.index("-c")
    assert command[copy_idx + 1] == "copy"
    assert command[-1] == str(part.merged)
    assert part.merged.read_bytes() == part.video.read_bytes() + part.audio.read_bytes()


def test_merge_part_skips_existing_target_without_calling_ffmpeg(tmp_path):
    part = _make_part(tmp_path)
    part.merged.write_bytes(b"sentinel")

    def forbidden_runner(argv, capture_output=True, text=True):
        raise AssertionError("ffmpeg must not run for an existing target")

    merged = merge_part(part, ffmpeg="ffmpeg", runner=forbidden_runner)

    assert merged == part.merged
    assert part.merged.read_bytes() == b"sentinel"


def test_merge_part_raises_when_ffmpeg_fails(tmp_path):
    part = _make_part(tmp_path)
    runner = FakeRunner(merge_ok=False)

    with pytest.raises(ResearchVideoError):
        merge_part(part, ffmpeg="ffmpeg", runner=runner)
    assert not part.merged.exists()


def test_merge_part_raises_when_output_missing_despite_exit_zero(tmp_path):
    part = _make_part(tmp_path)
    runner = FakeRunner(write_output=False)

    with pytest.raises(ResearchVideoError):
        merge_part(part, ffmpeg="ffmpeg", runner=runner)


def test_merge_part_raises_when_output_size_inconsistent(tmp_path):
    part = _make_part(tmp_path)

    def truncating_runner(argv, capture_output=True, text=True):
        Path(argv[-1]).write_bytes(b"tiny")
        return SimpleNamespace(returncode=0, stdout="", stderr="")

    with pytest.raises(ResearchVideoError, match="size"):
        merge_part(part, ffmpeg="ffmpeg", runner=truncating_runner)


def test_verify_part_passes_within_duration_tolerance(tmp_path):
    part = _make_part(tmp_path, duration=100.0)
    part.merged.write_bytes(b"m" * 10)
    runner = FakeRunner(probe_map={part.merged.name: (101.5, True, True)})

    result = verify_part(part, ffmpeg="ffmpeg", runner=runner)

    assert result["ok"]
    assert result["duration_ok"]
    assert result["streams_ok"]
    assert result["duration_actual"] == pytest.approx(101.5)
    assert result["tolerance"] == DURATION_TOLERANCE


def test_verify_part_fails_beyond_duration_tolerance(tmp_path):
    part = _make_part(tmp_path, duration=100.0)
    part.merged.write_bytes(b"m" * 10)
    runner = FakeRunner(probe_map={part.merged.name: (102.5, True, True)})

    result = verify_part(part, ffmpeg="ffmpeg", runner=runner)

    assert not result["ok"]
    assert not result["duration_ok"]


def test_verify_part_fails_when_audio_stream_missing(tmp_path):
    part = _make_part(tmp_path, duration=100.0)
    part.merged.write_bytes(b"m" * 10)
    runner = FakeRunner(probe_map={part.merged.name: (100.0, True, False)})

    result = verify_part(part, ffmpeg="ffmpeg", runner=runner)

    assert not result["ok"]
    assert not result["streams_ok"]


def _build_root(tmp_path):
    root = tmp_path / "research-videos"
    for part in ("P01",):
        _write_part(root / "BVAAA", part, duration=100.0)
    for part in ("P01", "P02"):
        _write_part(root / "BVBBB", part, duration=200.0)
    return root


def _probe_map_for(root, durations):
    return {
        str(root / bvid / f"{part}.merged.mp4"): (duration, True, True)
        for bvid, parts in durations.items()
        for part, duration in parts.items()
    }


def test_build_manifest_complete_when_all_parts_pass(tmp_path):
    root = _build_root(tmp_path)
    runner = FakeRunner(
        probe_map=_probe_map_for(
            root,
            {"BVAAA": {"P01": 100.0}, "BVBBB": {"P01": 200.0, "P02": 200.0}},
        )
    )

    manifest = build_manifest(
        root,
        ffmpeg="ffmpeg",
        runner=runner,
        expected_parts={"BVAAA": 1, "BVBBB": 2},
    )

    assert manifest["complete"] is True
    assert manifest["parts_total"] == 3
    assert [s["bvid"] for s in manifest["sources"]] == ["BVAAA", "BVBBB"]
    assert manifest["tools"]["yt_dlp_version"]
    assert manifest["tools"]["ffmpeg"]
    first = manifest["sources"][0]["parts"][0]
    for role in ("video", "audio", "merged"):
        assert first["files"][role]["bytes"] > 0
        assert len(first["files"][role]["sha256"]) == 64
    assert first["checks"]["ok"] is True
    written = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
    assert written["complete"] is True


def test_build_manifest_incomplete_when_any_part_fails(tmp_path):
    root = _build_root(tmp_path)
    runner = FakeRunner(
        probe_map=_probe_map_for(
            root,
            # BVBBB P02 is 60s beyond tolerance
            {"BVAAA": {"P01": 100.0}, "BVBBB": {"P01": 200.0, "P02": 260.0}},
        )
    )

    manifest = build_manifest(
        root,
        ffmpeg="ffmpeg",
        runner=runner,
        expected_parts={"BVAAA": 1, "BVBBB": 2},
    )

    assert manifest["complete"] is False
    failing = manifest["sources"][1]["parts"][1]
    assert failing["checks"]["ok"] is False
    assert failing["checks"]["duration_ok"] is False
    written = json.loads((root / "manifest.json").read_text(encoding="utf-8"))
    assert written["complete"] is False


def test_build_manifest_reuses_existing_merged_without_remerge(tmp_path):
    root = _build_root(tmp_path)
    existing = root / "BVAAA" / "P01.merged.mp4"
    existing.write_bytes(b"pre-existing merged bytes")
    runner = FakeRunner(
        probe_map=_probe_map_for(
            root,
            {"BVAAA": {"P01": 100.0}, "BVBBB": {"P01": 200.0, "P02": 200.0}},
        )
    )

    manifest = build_manifest(
        root,
        ffmpeg="ffmpeg",
        runner=runner,
        expected_parts={"BVAAA": 1, "BVBBB": 2},
    )

    assert manifest["complete"] is True
    assert existing.read_bytes() == b"pre-existing merged bytes"
    merge_commands = [c for c in runner.commands if c.count("-i") == 2]
    assert len(merge_commands) == 2  # only BVBBB P01/P02 were merged
    parts = manifest["sources"][0]["parts"][0]
    assert parts["merged_preexisting"] is True
