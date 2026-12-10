from dataclasses import dataclass, replace


@dataclass(frozen=True, slots=True)
class Card:
    card_id: int
    uid: int
    level: int
    quality: int
    grade: int
    power: int
    exp: int
    attributes: dict[int, int]


@dataclass(frozen=True, slots=True)
class GrowthCurve:
    exp_per_level: int
    base_attributes: dict[int, int]
    growth_per_level: dict[int, int]
    power_weights: dict[int, int]

    def stats(self, level: int) -> tuple[dict[int, int], int]:
        attributes = {
            attr_id: base + self.growth_per_level[attr_id] * (level - 1)
            for attr_id, base in self.base_attributes.items()
        }
        power = sum(value * self.power_weights[attr_id] for attr_id, value in attributes.items())
        return attributes, power

    def advance(self, card: Card, earned_exp: int) -> Card:
        levels, remaining_exp = divmod(card.exp + earned_exp, self.exp_per_level)
        level = card.level + levels
        attributes, power = self.stats(level)
        return replace(card, level=level, exp=remaining_exp, attributes=attributes, power=power)
