from dataclasses import dataclass


@dataclass(frozen=True, slots=True)
class RequestContext:
    slot_id: str
    session_id: str
    sequence: int


@dataclass(frozen=True, slots=True)
class Notification:
    name: str
    body: dict


@dataclass(frozen=True, slots=True)
class Outcome:
    body: dict
    notifications: tuple[Notification, ...] = ()
    ret_code: int = 0
