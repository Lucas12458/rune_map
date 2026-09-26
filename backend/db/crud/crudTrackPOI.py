from sqlalchemy import select
from db.core.database import SessionLocal
from db.models.trackPois import TrackPoi


# ============================================================================
# CREATE
# ============================================================================

def add_poi_to_track(
    track_id: int,
    poi_id: int,
    step_order: int = 0,
) -> TrackPoi:
    """Associate a point of interest with a track.

    Args:
        track_id: Identifier of the track.
        poi_id: Identifier of the point of interest.
        step_order: Sequential order of the POI along the track.

    Returns:
        The newly created TrackPoi association instance.
    """
    track_poi = TrackPoi(
        track_id=track_id,
        poi_id=poi_id,
        step_order=step_order,
    )

    with SessionLocal() as session:
        session.add(track_poi)
        session.commit()
        session.refresh(track_poi)
        return track_poi


# ============================================================================
# READ
# ============================================================================

def get_track_poi(track_id: int, poi_id: int) -> TrackPoi | None:
    """Retrieve a single track-POI link by its composite primary key.

    Args:
        track_id: Identifier of the track.
        poi_id: Identifier of the POI.

    Returns:
        The TrackPoi instance if found, None otherwise.
    """
    with SessionLocal() as session:
        return session.get(TrackPoi, (track_id, poi_id))


def get_pois_by_track_id(track_id: int) -> list[TrackPoi]:
    """Retrieve all POI associations for a given track, ordered by step.

    Args:
        track_id: Identifier of the track.

    Returns:
        List of TrackPoi associations sorted by step_order.
    """
    with SessionLocal() as session:
        stmt = (
            select(TrackPoi)
            .where(TrackPoi.track_id == track_id)
            .order_by(TrackPoi.step_order.asc())
        )
        return list(session.scalars(stmt).all())


def get_tracks_by_poi_id(poi_id: int) -> list[TrackPoi]:
    """Retrieve all track associations for a given POI.

    Args:
        poi_id: Identifier of the POI.

    Returns:
        List of TrackPoi associations linked to this POI.
    """
    with SessionLocal() as session:
        stmt = select(TrackPoi).where(TrackPoi.poi_id == poi_id)
        return list(session.scalars(stmt).all())


# ============================================================================
# UPDATE
# ============================================================================

def update_poi_step_order(
    track_id: int,
    poi_id: int,
    step_order: int,
) -> TrackPoi | None:
    """Update the step order of a POI inside a track.

    Args:
        track_id: Identifier of the track.
        poi_id: Identifier of the POI.
        step_order: New step order position.

    Returns:
        The updated TrackPoi instance, or None if not found.
    """
    with SessionLocal() as session:
        track_poi = session.get(TrackPoi, (track_id, poi_id))
        if track_poi is None:
            return None

        track_poi.step_order = step_order
        session.commit()
        session.refresh(track_poi)
        return track_poi


# ============================================================================
# DELETE
# ============================================================================

def remove_poi_from_track(track_id: int, poi_id: int) -> bool:
    """Remove a POI association from a track.

    Args:
        track_id: Identifier of the track.
        poi_id: Identifier of the POI.

    Returns:
        True if the link was removed, False if it was not found.
    """
    with SessionLocal() as session:
        track_poi = session.get(TrackPoi, (track_id, poi_id))
        if track_poi is None:
            return False

        session.delete(track_poi)
        session.commit()
        return True