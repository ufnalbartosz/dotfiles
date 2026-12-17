"""Pricing service that uses the models module."""

from decimal import Decimal

from shop.models import Item


def total(items: list[Item], discount: Decimal = Decimal("0")) -> Decimal:
    """Sum the subtotals and apply a fractional discount."""
    gross = sum((item.subtotal() for item in items), Decimal("0"))
    return gross * (1 - discount)


basket = [Item("tea", Decimal("4.50"), 2), Item("cake", Decimal("3.20"))]
print(total(basket, Decimal("0.1")))
