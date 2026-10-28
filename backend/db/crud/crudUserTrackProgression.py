from datetime import datetime, timezone
from sqlalchemy import select
from db.core.database import SessionLocal
from db.models.userTrackProgression import UserTrackProgression


# ============================================================================
# CREATE / RECORD SESSION
# ============================================================================

def create_track_progression(
    user_id: int,
    track_id: int,
    duration_seconds: int,
    distance_meters: float,
    pellets_collected: int = 0,
    xp_earned: int = 0,
    completed: bool = True,
    completed_at: datetime | None = None,
) -> UserTrackProgression:
    """Record a completed or aborted run session for a user.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track.
        duration_seconds: Elapsed time of the run.
        distance_meters: Total distance covered in meters.
        pellets_collected: Number of pellets collected during the run.
        xp_earned: XP points won during this session.
        completed: Whether the player completed the track to the arrival zone.
        completed_at: Timestamp of completion (defaults to UTC now).

    Returns:
        The newly created UserTrackProgression record.
    """
    with SessionLocal() as session:
        progression = UserTrackProgression(
            user_id=user_id,
            track_id=track_id,
            completed=completed,
            duration_seconds=duration_seconds,
            distance_meters=distance_meters,
            pellets_collected=pellets_collected,
            xp_earned=xp_earned,
            completed_at=completed_at or datetime.now(timezone.utc),
        )
        session.add(progression)
        session.commit()
        session.refresh(progression)
        session.expunge(progression)
        return progression


# ============================================================================
# READ
# ============================================================================

def get_progression_by_id(progression_id: int) -> UserTrackProgression | None:
    """Retrieve a specific run session record by its primary key.

    Args:
        progression_id: Identifier of the progression session.

    Returns:
        The UserTrackProgression instance if found, None otherwise.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression).where(UserTrackProgression.id == progression_id)
        progression = session.scalars(stmt).first()
        if progression is not None:
            session.expunge(progression)
        return progression


def get_user_progressions(
    user_id: int,
    track_id: int | None = None,
    completed_only: bool | None = None,
) -> list[UserTrackProgression]:
    """Retrieve all track progressions/sessions for a given user.

    Args:
        user_id: Identifier of the user.
        track_id: Optional filter for a specific track.
        completed_only: If True, returns only completed runs. If False,
            returns only abandoned ones. If None, returns all runs.

    Returns:
        A list of UserTrackProgression instances sorted by most recent first.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression).where(UserTrackProgression.user_id == user_id)

        if track_id is not None:
            stmt = stmt.where(UserTrackProgression.track_id == track_id)

        if completed_only is not None:
            stmt = stmt.where(UserTrackProgression.completed == completed_only)

        stmt = stmt.order_by(UserTrackProgression.completed_at.desc())
        progressions = list(session.scalars(stmt).all())
        session.expunge_all()
        return progressions


def has_user_completed_track(user_id: int, track_id: int) -> bool:
    """Check if a user has ever completed a given track at least once.

    Useful for UI badges or preventing first-completion bonus farming.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression.id).where(
            UserTrackProgression.user_id == user_id,
            UserTrackProgression.track_id == track_id,
            UserTrackProgression.completed.is_(True),
        ).limit(1)
        return session.scalars(stmt).first() is not None


def get_user_track_best_time(user_id: int, track_id: int) -> int | None:
    """Retrieve the fastest completion duration in seconds for a user on a track."""
    with SessionLocal() as session:
        stmt = (
            select(UserTrackProgression.duration_seconds)
            .where(
                UserTrackProgression.user_id == user_id,
                UserTrackProgression.track_id == track_id,
                UserTrackProgression.completed.is_(True),
            )
            .order_by(UserTrackProgression.duration_seconds.asc())
            .limit(1)
        )
        return session.scalars(stmt).first()


# ============================================================================
# DELETE
# ============================================================================

def delete_track_progression(progression_id: int, user_id: int) -> bool:
    """Delete a specific run progression record ensuring user ownership.

    Args:
        progression_id: Identifier of the progression entry to delete.
        user_id: Owner of the record.

    Returns:
        True if deleted, False if not found.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.id == progression_id,
            UserTrackProgression.user_id == user_id,
        )
        progression = session.scalars(stmt).first()
        if progression is None:
            return False

        session.delete(progression)
        session.commit()
        return True