"""Аннуитетный расчёт ипотечного платежа."""


def mortgage(principal: float, annual_rate_percent: float, months: int):
    """
    Возвращает (ежемесячный_платёж, общая_сумма, переплата).

    Контрольный пример из задания:
    100_000 руб., 12% годовых, 1 месяц → 101_000 / 101_000 / 1_000
    """
    if principal <= 0 or months <= 0 or annual_rate_percent < 0:
        raise ValueError("invalid input")

    if annual_rate_percent == 0:
        payment = principal / months
        total = float(principal)
        overpay = 0.0
        return payment, total, overpay

    monthly_rate = annual_rate_percent / 100.0 / 12.0

    # Для 1 месяца: тело + проценты за месяц
    if months == 1:
        payment = principal * (1 + monthly_rate)
        total = payment
        overpay = total - principal
        return payment, total, overpay

    factor = (1 + monthly_rate) ** months
    payment = principal * monthly_rate * factor / (factor - 1)
    total = payment * months
    overpay = total - principal
    return payment, total, overpay
