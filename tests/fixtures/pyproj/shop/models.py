"""Domain models for the spike project."""

from dataclasses import dataclass
from decimal import Decimal


@dataclass(frozen=True)
class Item:
    """A line item in a basket."""

    name: str
    price: Decimal
    quantity: int = 1

    def subtotal(self) -> Decimal:
        """Return price times quantity."""
        return self.price * self.quantity
