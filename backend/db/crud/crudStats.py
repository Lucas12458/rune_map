from datetime import datetime, timezone
from db.core.database import SessionLocal
from db.models.userStats import UserStats


def get_or_create_user_stats(user_id: int) -> UserStats:
    """Retrieve user stats or initialize a default record if none exists."""
    with SessionLocal() as session:
        stats = session.get(UserStats, user_id)
        if stats is None:
            stats = UserStats(user_id=user_id)
            session.add(stats)
            session.commit()
            session.refresh(stats)
        return stats


def sync_user_stats(
    user_id: int,
    total_completed_tracks: int,
    total_distance_meters: float,
    total_pellets_eaten: int,
    total_enemies_killed: int,
) -> UserStats:
    """Merge local player stats with stored server stats using max values."""
    with SessionLocal() as session:
        stats = session.get(UserStats, user_id)
        if stats is None:
            stats = UserStats(
                user_id=user_id,
                total_completed_tracks=0,
                total_distance_meters=0.0,
                total_pellets_eaten=0,
                total_enemies_killed=0,
            )
            session.add(stats)

        stats.total_completed_tracks = max(
            stats.total_completed_tracks or 0,
            total_completed_tracks,
        )
        stats.total_distance_meters = max(
            stats.total_distance_meters or 0.0,
            total_distance_meters,
        )
        stats.total_pellets_eaten = max(
            stats.total_pellets_eaten or 0,
            total_pellets_eaten,
        )
        stats.total_enemies_killed = max(
            stats.total_enemies_killed or 0,
            total_enemies_killed,
        )
        stats.updated_at = datetime.now(timezone.utc)

        session.commit()
        session.refresh(stats)
        return stats