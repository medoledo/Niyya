from django.db import models


class AccountKind(models.TextChoices):
    CASH = "cash", "Cash"
    BANK = "bank", "Bank account"
    MOBILE_WALLET = "mobile_wallet", "Mobile wallet"
    OTHER = "other", "Other"


class CategoryKind(models.TextChoices):
    EXPENSE = "expense", "Expense"
    INCOME = "income", "Income"


class TransactionKind(models.TextChoices):
    EXPENSE = "expense", "Expense"
    INCOME = "income", "Income"


class IncomeType(models.TextChoices):
    ALLOWANCE = "allowance", "Allowance"
    SALARY = "salary", "Salary"
    GIFT = "gift", "Gift"
    WINDFALL = "windfall", "Windfall"
    OTHER = "other", "Other"


class TransactionSource(models.TextChoices):
    MANUAL = "manual", "Manual"
    SMS = "sms", "SMS"
    OCR = "ocr", "Receipt scan"
    ASSISTANT = "assistant", "Assistant"
    RECURRING = "recurring", "Recurring"
    IMPORT = "import", "Import"


class TransactionStatus(models.TextChoices):
    PENDING = "pending", "Pending review"
    CONFIRMED = "confirmed", "Confirmed"


class TransferStatus(models.TextChoices):
    PENDING = "pending", "Pending"
    CONFIRMED = "confirmed", "Confirmed"


class Certainty(models.TextChoices):
    GUARANTEED = "guaranteed", "Guaranteed"
    EXPECTED = "expected", "Expected"


class Cadence(models.TextChoices):
    WEEKLY = "weekly", "Weekly"
    BIWEEKLY = "biweekly", "Every two weeks"
    MONTHLY = "monthly", "Monthly"


class EnvelopeKind(models.TextChoices):
    NEEDS = "needs", "Needs"
    FUN = "fun", "Fun"
    CUSTOM = "custom", "Custom"


class EnvelopePeriod(models.TextChoices):
    WEEKLY = "weekly", "Weekly"
    MONTHLY = "monthly", "Monthly"


class AllocationMode(models.TextChoices):
    FIXED = "fixed", "Fixed amounts"
    PERCENTAGE = "percentage", "Percentage of income"
    HYBRID = "hybrid", "Hybrid"


class GoalType(models.TextChoices):
    EMERGENCY = "emergency", "Emergency buffer"
    PURCHASE = "purchase", "Purchase"
    EVENT = "event", "Event or trip"
    GENERAL = "general", "General savings"


class GoalStatus(models.TextChoices):
    ACTIVE = "active", "Active"
    PAUSED = "paused", "Paused"
    COMPLETED = "completed", "Completed"
    ARCHIVED = "archived", "Archived"


class ContributionKind(models.TextChoices):
    DEPOSIT = "deposit", "Deposit"
    WITHDRAWAL = "withdrawal", "Withdrawal"


class ContributionSource(models.TextChoices):
    MANUAL = "manual", "Manual"
    ALLOWANCE = "allowance", "Allowance"
    WINDFALL = "windfall", "Windfall"
    WISHLIST = "wishlist", "Wishlist conversion"
    OTHER = "other", "Other"


class WishlistStatus(models.TextChoices):
    CONSIDERING = "considering", "Considering"
    PLANNED = "planned", "Planned"
    PURCHASED = "purchased", "Purchased"
    ARCHIVED = "archived", "Archived"


class AffordabilityVerdict(models.TextChoices):
    YES = "yes", "Yes"
    YES_WITH_TRADEOFF = "yes_with_tradeoff", "Yes, with a tradeoff"
    WAIT = "wait", "Wait"
    NO = "no", "No"
