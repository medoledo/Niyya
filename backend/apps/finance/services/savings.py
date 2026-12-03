from datetime import date

from django.db.models import Q, Sum

from ..enums import ContributionKind, GoalStatus
from ..models import GoalContribution, SavingsGoal


def _net_contributions(queryset) -> int:
    totals = queryset.aggregate(
        deposits=Sum("amount_minor", filter=Q(kind=ContributionKind.DEPOSIT)),
        withdrawals=Sum("amount_minor", filter=Q(kind=ContributionKind.WITHDRAWAL)),
    )
    return (totals["deposits"] or 0) - (totals["withdrawals"] or 0)


def goal_saved_minor(goal: SavingsGoal) -> int:
    return _net_contributions(goal.contributions.all())


def goal_remaining_minor(goal: SavingsGoal) -> int:
    return max(goal.target_minor - goal_saved_minor(goal), 0)


def goal_progress(goal: SavingsGoal) -> float:
    if goal.target_minor <= 0:
        return 0.0
    return min(goal_saved_minor(goal) / goal.target_minor, 1.0)


def goal_summary(goal: SavingsGoal) -> dict:
    saved = goal_saved_minor(goal)
    remaining = max(goal.target_minor - saved, 0)
    return {
        "id": str(goal.id),
        "name": goal.name,
        "goal_type": goal.goal_type,
        "target_minor": goal.target_minor,
        "saved_minor": saved,
        "remaining_minor": remaining,
        "progress": round(min(saved / goal.target_minor, 1.0), 4)
        if goal.target_minor
        else 0.0,
        "target_date": goal.target_date.isoformat() if goal.target_date else None,
        "priority": goal.priority,
        "status": goal.status,
    }


def goal_summaries(user, include_archived: bool = False) -> list[dict]:
    goals = SavingsGoal.objects.filter(user=user)
    if not include_archived:
        goals = goals.exclude(status=GoalStatus.ARCHIVED)
    return [goal_summary(goal) for goal in goals]


def total_protected_savings_minor(user) -> int:
    contributions = GoalContribution.objects.filter(user=user).exclude(
        goal__status=GoalStatus.ARCHIVED
    )
    return _net_contributions(contributions)


def contributions_net_for_period(user, start, end) -> int:
    contributions = GoalContribution.objects.filter(
        user=user,
        occurred_at__gte=start,
        occurred_at__lt=end,
    ).exclude(goal__status=GoalStatus.ARCHIVED)
    return _net_contributions(contributions)


def months_until(reference: date, target: date | None) -> int | None:
    if target is None:
        return None
    days = (target - reference).days
    if days <= 0:
        return 0
    return max((days + 29) // 30, 1)
