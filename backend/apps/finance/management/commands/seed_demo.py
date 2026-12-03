from datetime import time, timedelta

from django.contrib.auth import get_user_model
from django.core.management.base import BaseCommand
from django.db import transaction
from django.utils import timezone

from apps.accounts.models import UserSettings
from apps.finance.enums import (
    AccountKind,
    Cadence,
    CategoryKind,
    Certainty,
    ContributionSource,
    EnvelopeKind,
    EnvelopePeriod,
    GoalType,
    IncomeType,
    TransactionKind,
    TransactionSource,
    TransactionStatus,
    WishlistStatus,
)
from apps.finance.models import (
    Account,
    BalanceAdjustment,
    CashCount,
    Category,
    Commitment,
    Envelope,
    GoalContribution,
    IncomeSource,
    Policy,
    SavingsGoal,
    Transaction,
    WishlistItem,
)
from apps.finance.services.engine import monthly_dashboard
from apps.finance.services.periods import financial_date

User = get_user_model()


class Command(BaseCommand):
    help = "Create a demo user with an editable allowance preset and starter data."

    def add_arguments(self, parser):
        parser.add_argument("--username", default="demo")
        parser.add_argument("--password", default="niyya-demo-123")
        parser.add_argument(
            "--reset",
            action="store_true",
            help="Delete the demo user's existing finance data before seeding.",
        )

    @transaction.atomic
    def handle(self, *args, **options):
        username = options["username"]
        password = options["password"]

        user, created = User.objects.get_or_create(username=username)
        if created or not user.check_password(password):
            user.set_password(password)
            user.save(update_fields=["password"])

        settings_obj, _ = UserSettings.objects.get_or_create(user=user)
        settings_obj.currency_code = "EGP"
        settings_obj.timezone_name = "Africa/Cairo"
        settings_obj.day_cutoff_hour = 4
        settings_obj.week_starts_on = 5
        settings_obj.daily_report_time = time(21, 0)
        settings_obj.onboarding_completed = True
        settings_obj.save()

        policy, _ = Policy.objects.get_or_create(user=user)
        policy.minimum_savings_rate = 10
        policy.buffer_target_minor = 150_000
        policy.windfall_savings_pct = 60
        policy.windfall_wishlist_pct = 20
        policy.windfall_fun_pct = 20
        policy.default_envelope_period = EnvelopePeriod.WEEKLY
        policy.save()

        if options["reset"]:
            Transaction.objects.filter(user=user).delete()
            Commitment.objects.filter(user=user).delete()
            Envelope.objects.filter(user=user).delete()
            IncomeSource.objects.filter(user=user).delete()
            WishlistItem.objects.filter(user=user).delete()
            GoalContribution.objects.filter(user=user).delete()
            SavingsGoal.objects.filter(user=user).delete()
            BalanceAdjustment.objects.filter(user=user).delete()
            CashCount.objects.filter(user=user).delete()
            Category.objects.filter(user=user).delete()
            Account.objects.filter(user=user).delete()

        cash, _ = Account.objects.get_or_create(
            user=user,
            name="Cash",
            defaults={"kind": AccountKind.CASH, "opening_balance_minor": 145_000},
        )
        cash.opening_balance_minor = 145_000
        cash.save(update_fields=["opening_balance_minor", "updated_at"])
        wallet, _ = Account.objects.get_or_create(
            user=user,
            name="Vodafone Cash",
            defaults={"kind": AccountKind.MOBILE_WALLET, "opening_balance_minor": 0},
        )

        categories = {}
        for name, kind, color in [
            ("Food", CategoryKind.EXPENSE, "#D97706"),
            ("Transport", CategoryKind.EXPENSE, "#2563EB"),
            ("Fun", CategoryKind.EXPENSE, "#DB2777"),
            ("Bills", CategoryKind.EXPENSE, "#64748B"),
            ("Gifts", CategoryKind.INCOME, "#16A34A"),
            ("Allowance", CategoryKind.INCOME, "#0B6E4F"),
        ]:
            category, _ = Category.objects.get_or_create(
                user=user,
                kind=kind,
                name=name,
                defaults={"color": color},
            )
            categories[name] = category

        fun_envelope, _ = Envelope.objects.get_or_create(
            user=user,
            name="Fun",
            defaults={
                "kind": EnvelopeKind.FUN,
                "amount_minor": 40_000,
                "period": EnvelopePeriod.WEEKLY,
                "category": categories["Fun"],
                "sort_order": 1,
            },
        )
        fun_envelope.kind = EnvelopeKind.FUN
        fun_envelope.amount_minor = 40_000
        fun_envelope.period = EnvelopePeriod.WEEKLY
        fun_envelope.category = categories["Fun"]
        fun_envelope.save()

        essentials, _ = Envelope.objects.get_or_create(
            user=user,
            name="Essentials",
            defaults={
                "kind": EnvelopeKind.NEEDS,
                "amount_minor": 50_000,
                "period": EnvelopePeriod.MONTHLY,
                "category": categories["Food"],
                "sort_order": 0,
            },
        )
        essentials.kind = EnvelopeKind.NEEDS
        essentials.amount_minor = 50_000
        essentials.period = EnvelopePeriod.MONTHLY
        essentials.category = categories["Food"]
        essentials.save()

        today = financial_date(
            timezone.now(),
            settings_obj.tz,
            settings_obj.day_cutoff_hour,
        )

        income_source, _ = IncomeSource.objects.get_or_create(
            user=user,
            name="Monthly allowance",
            defaults={
                "kind": IncomeType.ALLOWANCE,
                "amount_minor": 300_000,
                "cadence": Cadence.MONTHLY,
                "next_date": today.replace(day=1),
                "certainty": Certainty.GUARANTEED,
                "account": cash,
                "category": categories["Allowance"],
            },
        )
        income_source.amount_minor = 300_000
        income_source.cadence = Cadence.MONTHLY
        income_source.certainty = Certainty.GUARANTEED
        income_source.account = cash
        income_source.category = categories["Allowance"]
        income_source.is_active = True
        income_source.save()

        commitment, _ = Commitment.objects.get_or_create(
            user=user,
            name="Phone bill",
            defaults={
                "amount_minor": 15_000,
                "cadence": Cadence.MONTHLY,
                "next_due_date": today + timedelta(days=5),
                "certainty": Certainty.GUARANTEED,
                "account": wallet,
                "category": categories["Bills"],
            },
        )
        commitment.amount_minor = 15_000
        commitment.cadence = Cadence.MONTHLY
        commitment.next_due_date = today + timedelta(days=5)
        commitment.certainty = Certainty.GUARANTEED
        commitment.account = wallet
        commitment.category = categories["Bills"]
        commitment.is_active = True
        commitment.save()

        has_transactions = Transaction.objects.filter(user=user).exists()
        if not has_transactions:
            Transaction.objects.create(
                user=user,
                account=cash,
                category=categories["Allowance"],
                kind=TransactionKind.INCOME,
                income_type=IncomeType.ALLOWANCE,
                amount_minor=300_000,
                occurred_at=timezone.now() - timedelta(days=1),
                source=TransactionSource.IMPORT,
                status=TransactionStatus.CONFIRMED,
                external_ref="seed-allowance",
                note="Demo allowance received.",
            )
            Transaction.objects.create(
                user=user,
                account=cash,
                category=categories["Food"],
                envelope=essentials,
                kind=TransactionKind.EXPENSE,
                amount_minor=5_000,
                occurred_at=timezone.now() - timedelta(hours=6),
                merchant="Koshary",
                source=TransactionSource.IMPORT,
                status=TransactionStatus.CONFIRMED,
                external_ref="seed-lunch",
            )
            Transaction.objects.create(
                user=user,
                account=cash,
                category=categories["Fun"],
                envelope=fun_envelope,
                kind=TransactionKind.EXPENSE,
                amount_minor=12_000,
                occurred_at=timezone.now() - timedelta(hours=3),
                merchant="Coffee with friends",
                source=TransactionSource.IMPORT,
                status=TransactionStatus.CONFIRMED,
                external_ref="seed-fun",
            )

        emergency_goal, _ = SavingsGoal.objects.get_or_create(
            user=user,
            name="Emergency buffer",
            defaults={
                "goal_type": GoalType.EMERGENCY,
                "target_minor": 300_000,
                "target_date": today + timedelta(days=90),
                "priority": 1,
            },
        )
        if not emergency_goal.contributions.exists():
            GoalContribution.objects.create(
                user=user,
                goal=emergency_goal,
                amount_minor=100_000,
                occurred_at=timezone.now() - timedelta(days=40),
                source=ContributionSource.ALLOWANCE,
                note="Demo savings set aside over previous months.",
            )

        headphones_goal, _ = SavingsGoal.objects.get_or_create(
            user=user,
            name="Headphones",
            defaults={
                "goal_type": GoalType.PURCHASE,
                "target_minor": 250_000,
                "target_date": today + timedelta(days=120),
                "priority": 2,
            },
        )
        if not headphones_goal.contributions.exists():
            GoalContribution.objects.create(
                user=user,
                goal=headphones_goal,
                amount_minor=45_000,
                occurred_at=timezone.now() - timedelta(days=20),
                source=ContributionSource.MANUAL,
                note="Demo wishlist funding.",
            )

        WishlistItem.objects.get_or_create(
            user=user,
            name="Headphones",
            defaults={
                "estimated_cost_minor": 250_000,
                "desired_by": today + timedelta(days=120),
                "priority": 2,
                "status": WishlistStatus.CONSIDERING,
                "converted_goal": headphones_goal,
            },
        )

        dashboard = monthly_dashboard(user)
        self.stdout.write(self.style.SUCCESS("Demo data ready."))
        self.stdout.write(f"  login: {username}")
        self.stdout.write(f"  password: {password}")
        self.stdout.write(f"  currency: {settings_obj.currency_code}")
        self.stdout.write(
            f"  safe to spend today: {dashboard['daily_safe_to_spend_minor'] / 100:.2f}"
        )
        self.stdout.write(
            f"  safe this month: {dashboard['safe_to_spend_minor'] / 100:.2f}"
        )

