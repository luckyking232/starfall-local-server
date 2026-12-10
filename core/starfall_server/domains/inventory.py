from dataclasses import dataclass, replace


class InvalidMaterial(ValueError):
    pass


class InsufficientInventory(ValueError):
    pass


@dataclass(frozen=True, slots=True)
class Item:
    uid: int
    item_id: int
    count: int

    def spend(self, quantity: int) -> "Item":
        if type(quantity) is not int or quantity <= 0:
            raise ValueError("quantity must be a positive integer")
        if quantity > self.count:
            raise InsufficientInventory
        return replace(self, count=self.count - quantity)


def spend_growth_items(
    items: list[Item],
    spends: dict[int, int],
    exp_per_item: dict[int, int],
    coin_item_id: int,
    coins_per_item: int,
) -> tuple[list[Item], int]:
    owned = {item.uid: item for item in items}
    changes = []
    earned_exp = 0
    total_coins = 0
    for uid, quantity in sorted(spends.items()):
        item = owned.get(uid)
        if item is None or item.item_id not in exp_per_item:
            raise InvalidMaterial
        changes.append(item.spend(quantity))
        earned_exp += exp_per_item[item.item_id] * quantity
        total_coins += coins_per_item * quantity

    coins = next((item for item in items if item.item_id == coin_item_id), None)
    if coins is None:
        raise InsufficientInventory
    changes.append(coins.spend(total_coins))
    return changes, earned_exp
