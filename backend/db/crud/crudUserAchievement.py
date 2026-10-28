from datetime import datetime, timezone
from sqlalchemy import select
from db.core.database import SessionLocal
from db.models.userAchievement import UserAchievement


# ============================================================================
# CREATE / UNLOCK
# ============================================================================

def unlock_achievement(
    user_id: int,
    achievement_id: str,
    unlocked_at: datetime | None = None,
) -> UserAchievement | None:
    """Unlock an achievement for a user.

    If the achievement was already unlocked, returns the existing record
    without duplicating.

    Args:
        user_id: Identifier of the user.
        achievement_id: Unique string identifier of the achievement.
        unlocked_at: Timestamp when the achievement was achieved locally.

    Returns:
        The created or existing UserAchievement record.
    """
    with SessionLocal() as session:
        stmt = select(UserAchievement).where(
            UserAchievement.user_id == user_id,
            UserAchievement.achievement_id == achievement_id,
        )
        existing = session.scalars(stmt).first()
        if existing is not None:
            session.expunge(existing)
            return existing

        achievement = UserAchievement(
            user_id=user_id,
            achievement_id=achievement_id,
            unlocked_at=unlocked_at or datetime.now(timezone.utc),
        )
        session.add(achievement)
        session.commit()
        session.refresh(achievement)
        session.expunge(achievement)
        return achievement


def bulk_unlock_achievements(
    user_id: int,
    achievements_data: list[tuple[str, datetime]],
) -> list[UserAchievement]:
    """Unlock multiple achievements at once (used by sync endpoint).

    Filters out already unlocked achievements before inserting.

    Args:
        user_id: Identifier of the user.
        achievements_data: List of tuples containing (achievement_id, unlocked_at).

    Returns:
        List of newly created UserAchievement records.
    """
    if not achievements_data:
        return []

    with SessionLocal() as session:
        stmt = select(UserAchievement.achievement_id).where(
            UserAchievement.user_id == user_id
        )
        existing_ids = set(session.scalars(stmt).all())

        new_records: list[UserAchievement] = []
        for achievement_id, unlocked_at in achievements_data:
            if achievement_id not in existing_ids:
                record = UserAchievement(
                    user_id=user_id,
                    achievement_id=achievement_id,
                    unlocked_at=unlocked_at,
                )
                session.add(record)
                existing_ids.add(achievement_id)
                new_records.append(record)

        if new_records:
            session.commit()
            for record in new_records:
                session.refresh(record)
            session.expunge_all()

        return new_records


# ============================================================================
# READ
# ============================================================================

def get_user_achievement(
    user_id: int, achievement_id: str
) -> UserAchievement | None:
    """Retrieve a specific achievement record for a user.

    Args:
        user_id: Identifier of the user.
        achievement_id: Unique string identifier of the achievement.

    Returns:
        The UserAchievement instance if found, None otherwise.
    """
    with SessionLocal() as session:
        stmt = select(UserAchievement).where(
            UserAchievement.user_id == user_id,
            UserAchievement.achievement_id == achievement_id,
        )
        achievement = session.scalars(stmt).first()
        if achievement is not None:
            session.expunge(achievement)
        return achievement


def get_user_achievements(user_id: int) -> list[UserAchievement]:
    """Retrieve all unlocked achievements for a given user.

    Args:
        user_id: Identifier of the user.

    Returns:
        List of UserAchievement instances ordered chronologically by unlock date.
    """
    with SessionLocal() as session:
        stmt = (
            select(UserAchievement)
            .where(UserAchievement.user_id == user_id)
            .order_by(UserAchievement.unlocked_at.asc())
        )
        achievements = list(session.scalars(stmt).all())
        session.expunge_all()
        return achievements


def get_user_achievement_ids(user_id: int) -> list[str]:
    """Retrieve only the list of unlocked achievement IDs for a user.

    Lightweight query optimized for status checks and batch verification.
    """
    with SessionLocal() as session:
        stmt = select(UserAchievement.achievement_id).where(
            UserAchievement.user_id == user_id
        )
        return list(session.scalars(stmt).all())


def has_unlocked_achievement(user_id: int, achievement_id: str) -> bool:
    """Check whether a user has unlocked a specific achievement."""
    with SessionLocal() as session:
        stmt = select(UserAchievement.id).where(
            UserAchievement.user_id == user_id,
            UserAchievement.achievement_id == achievement_id,
        ).limit(1)
        return session.scalars(stmt).first() is not None


# ============================================================================
# DELETE
# ============================================================================

def delete_user_achievement(user_id: int, achievement_id: str) -> bool:
    """Delete an unlocked achievement record for a user.

    Args:
        user_id: Identifier of the user.
        achievement_id: Unique string identifier of the achievement.

    Returns:
        True if deleted, False if not found.
    """
    with SessionLocal() as session:
        stmt = select(UserAchievement).where(
            UserAchievement.user_id == user_id,
            UserAchievement.achievement_id == achievement_id,
        )
        achievement = session.scalars(stmt).first()
        if achievement is None:
            return False

        session.delete(achievement)
        session.commit()
        return True