from datetime import datetime, timezone
from sqlalchemy import select
from db.core.database import SessionLocal
from db.models.userTrackProgression import UserTrackProgression


# ============================================================================
# CREATE / RECORD SESSION / START TRACK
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


def start_track_progression(user_id: int, track_id: int) -> UserTrackProgression:
    """Start or reset a track progression for a user.

    If a record already exists, it resets completion status to False, resets run metrics,
    and updates the timestamp.
    Otherwise, creates a new progression entry.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track to start.

    Returns:
        The created or updated UserTrackProgression instance.
    """
    with SessionLocal() as session:
        stmt = (
            select(UserTrackProgression)
            .where(
                UserTrackProgression.user_id == user_id,
                UserTrackProgression.track_id == track_id,
            )
            .order_by(UserTrackProgression.completed_at.desc())
        )
        progression = session.scalars(stmt).first()

        now = datetime.now(timezone.utc)
        if progression is None:
            progression = UserTrackProgression(
                user_id=user_id,
                track_id=track_id,
                completed=False,
                duration_seconds=0,
                distance_meters=0.0,
                pellets_collected=0,
                xp_earned=0,
                completed_at=now,
            )
            session.add(progression)
        else:
            progression.completed = False
            progression.completed_at = now
            progression.duration_seconds = 0
            progression.distance_meters = 0.0
            progression.pellets_collected = 0
            progression.xp_earned = 0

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


def get_track_progression(
    user_id: int, track_id: int
) -> UserTrackProgression | None:
    """Retrieve progression for a specific user and track.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track.

    Returns:
        The UserTrackProgression instance if found, None otherwise.
    """
    with SessionLocal() as session:
        stmt = (
            select(UserTrackProgression)
            .where(
                UserTrackProgression.user_id == user_id,
                UserTrackProgression.track_id == track_id,
            )
            .order_by(UserTrackProgression.completed_at.desc())
        )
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
# UPDATE
# ============================================================================

def complete_track_progression(
    user_id: int, track_id: int
) -> UserTrackProgression | None:
    """Mark a user's track progression as completed.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track.

    Returns:
        The updated UserTrackProgression instance, or None if not found.
    """
    with SessionLocal() as session:
        stmt = (
            select(UserTrackProgression)
            .where(
                UserTrackProgression.user_id == user_id,
                UserTrackProgression.track_id == track_id,
            )
            .order_by(UserTrackProgression.completed_at.desc())
        )
        progression = session.scalars(stmt).first()
        if progression is None:
            return None

        progression.completed = True
        session.commit()
        session.refresh(progression)
        session.expunge(progression)
        return progression


def update_track_progression_status(
    user_id: int, track_id: int, is_completed: bool
) -> UserTrackProgression | None:
    """Explicitly update the completion status of a track progression.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track.
        is_completed: New completion status.

    Returns:
        The updated UserTrackProgression instance, or None if not found.
    """
    with SessionLocal() as session:
        stmt = (
            select(UserTrackProgression)
            .where(
                UserTrackProgression.user_id == user_id,
                UserTrackProgression.track_id == track_id,
            )
            .order_by(UserTrackProgression.completed_at.desc())
        )
        progression = session.scalars(stmt).first()
        if progression is None:
            return None

        progression.completed = is_completed
        session.commit()
        session.refresh(progression)
        session.expunge(progression)
        return progression


# ============================================================================
# DELETE
# ============================================================================

def delete_track_progression(user_id: int, track_id: int) -> bool:
    """Delete a user's track progression record.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track.

    Returns:
        True if the record was deleted, False if it was not found.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.user_id == user_id,
            UserTrackProgression.track_id == track_id,
        )
        progression = session.scalars(stmt).first()
        if progression is None:
            return False

        session.delete(progression)
        session.commit()
        return True
