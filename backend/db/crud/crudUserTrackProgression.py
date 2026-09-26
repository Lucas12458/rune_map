from datetime import datetime, timezone
from sqlalchemy import select
from db.core.database import SessionLocal
from db.models.userTrackProgression import UserTrackProgression


# ============================================================================
# CREATE / START TRACK
# ============================================================================

def start_track_progression(user_id: int, track_id: int) -> UserTrackProgression:
    """Start or reset a track progression for a user.

    If a record already exists, it resets completion status to False and updates started_at.
    Otherwise, creates a new progression entry.

    Args:
        user_id: Identifier of the user.
        track_id: Identifier of the track to start.

    Returns:
        The created or updated UserTrackProgression instance.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.user_id == user_id,
            UserTrackProgression.track_id == track_id,
        )
        progression = session.scalars(stmt).first()

        if progression is None:
            progression = UserTrackProgression(
                user_id=user_id,
                track_id=track_id,
                is_completed=False,
            )
            session.add(progression)
        else:
            progression.is_completed = False
            progression.started_at = datetime.now(timezone.utc)

        session.commit()
        session.refresh(progression)
        return progression


# ============================================================================
# READ
# ============================================================================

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
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.user_id == user_id,
            UserTrackProgression.track_id == track_id,
        )
        return session.scalars(stmt).first()


def get_user_progressions(
    user_id: int, completed_only: bool | None = None
) -> list[UserTrackProgression]:
    """Retrieve all track progressions for a given user.

    Args:
        user_id: Identifier of the user.
        completed_only: If True, returns only completed tracks. If False,
            returns only ongoing tracks. If None, returns all progressions.

    Returns:
        A list of UserTrackProgression instances.
    """
    with SessionLocal() as session:
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.user_id == user_id
        )
        if completed_only is not None:
            stmt = stmt.where(UserTrackProgression.is_completed == completed_only)

        stmt = stmt.order_by(UserTrackProgression.started_at.desc())
        return list(session.scalars(stmt).all())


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
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.user_id == user_id,
            UserTrackProgression.track_id == track_id,
        )
        progression = session.scalars(stmt).first()
        if progression is None:
            return None

        progression.is_completed = True
        session.commit()
        session.refresh(progression)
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
        stmt = select(UserTrackProgression).where(
            UserTrackProgression.user_id == user_id,
            UserTrackProgression.track_id == track_id,
        )
        progression = session.scalars(stmt).first()
        if progression is None:
            return None

        progression.is_completed = is_completed
        session.commit()
        session.refresh(progression)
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