"""Development fixture and rules for the synthetic-v1 slot format."""

from ..domains.characters import Card, GrowthCurve
from ..domains.inventory import Item


VERSION = "synthetic-v1"
PRIMARY_MATERIAL_ID = 910001
SECONDARY_MATERIAL_ID = 910002
COIN_ID = 910003
EXP_PER_ITEM = {PRIMARY_MATERIAL_ID: 120, SECONDARY_MATERIAL_ID: 140}
COINS_PER_ITEM = 5

_POWER_WEIGHTS = {1: 1, 2: 4}
_CURVES = {
    900001: GrowthCurve(
        exp_per_level=100, base_attributes={1: 100, 2: 10},
        growth_per_level={1: 12, 2: 3}, power_weights=_POWER_WEIGHTS,
    ),
    900002: GrowthCurve(
        exp_per_level=100, base_attributes={1: 120, 2: 16},
        growth_per_level={1: 8, 2: 4}, power_weights=_POWER_WEIGHTS,
    ),
}
_FIRST_UID = 2**53 + 1
_UIDS_PER_SLOT = 8


def _fixture_card(card_id: int, uid: int, level: int, exp: int) -> Card:
    attributes, power = _CURVES[card_id].stats(level)
    return Card(card_id, uid, level, quality=1, grade=0, power=power, exp=exp, attributes=attributes)


def fixture(slot_number: int) -> tuple[tuple[Card, ...], tuple[Item, ...]]:
    first_uid = _FIRST_UID + (slot_number - 1) * _UIDS_PER_SLOT
    cards = (
        _fixture_card(900001, first_uid + 3, level=1, exp=0),
        _fixture_card(900002, first_uid + 4, level=3, exp=20),
    )
    items = (
        Item(first_uid, PRIMARY_MATERIAL_ID, 40),
        Item(first_uid + 1, SECONDARY_MATERIAL_ID, 20),
        Item(first_uid + 2, COIN_ID, 200),
    )
    return cards, items


def advance(card: Card, earned_exp: int) -> Card:
    return _CURVES[card.card_id].advance(card, earned_exp)
