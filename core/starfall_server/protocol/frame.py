from dataclasses import dataclass
from struct import Struct


MAX_BODY_SIZE = 1 << 20
_U32_MAX = (1 << 32) - 1
_HEADER = Struct(">II")


@dataclass(frozen=True, slots=True)
class Frame:
    command: int
    payload: bytes


class FrameDecodeError(ValueError):
    """Fatal stream error with the complete frames decoded by the failing call."""

    def __init__(self, message: str, completed_frames: tuple[Frame, ...] = ()):
        super().__init__(message)
        self.completed_frames = completed_frames


def encode_frame(command: int, payload: bytes) -> bytes:
    if type(command) is not int or not 0 <= command <= _U32_MAX:
        raise ValueError("frame command must be a uint32")
    if not isinstance(payload, bytes):
        raise TypeError("frame payload must be bytes")
    if len(payload) > MAX_BODY_SIZE:
        raise ValueError("frame body exceeds size limit")
    return _HEADER.pack(len(payload), command) + payload


class FrameDecoder:
    """Incremental decoder retaining only the unfinished header or payload."""

    def __init__(self, max_body_size: int = MAX_BODY_SIZE):
        if type(max_body_size) is not int or not 0 <= max_body_size <= _U32_MAX:
            raise ValueError("max_body_size must be a uint32")
        self._limit = max_body_size
        self._buffer = bytearray()
        self._pending: tuple[int, int] | None = None
        self._failed = False

    def feed(self, chunk: bytes) -> list[Frame]:
        """Decode complete frames, reporting any valid prefix on a fatal error."""
        if self._failed:
            raise FrameDecodeError("frame decoder cannot continue after an invalid stream")

        frames = []
        data = memoryview(chunk)
        offset = 0
        while offset < len(data):
            target = _HEADER.size if self._pending is None else self._pending[0]
            end = min(len(data), offset + target - len(self._buffer))
            self._buffer.extend(data[offset:end])
            offset = end
            if len(self._buffer) < target:
                break

            if self._pending is None:
                size, command = _HEADER.unpack(self._buffer)
                self._buffer.clear()
                if size > self._limit:
                    self._failed = True
                    raise FrameDecodeError("frame body exceeds size limit", tuple(frames))
                if size:
                    self._pending = (size, command)
                    continue
            else:
                _, command = self._pending
            frames.append(Frame(command, bytes(self._buffer)))
            self._buffer.clear()
            self._pending = None

        return frames

    def finish(self) -> None:
        """Check that end of stream coincides with a frame boundary."""
        if self._failed:
            raise FrameDecodeError("frame decoder cannot continue after an invalid stream")
        if self._pending is not None or self._buffer:
            self._failed = True
            raise FrameDecodeError("truncated frame at end of stream")
