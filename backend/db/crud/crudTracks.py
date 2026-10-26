from geoalchemy2 import WKTElement
from sqlalchemy import select
from db.core.database import SessionLocal
from db.models.tracks import Track


# ============================================================================
# CREATE
# ============================================================================

def add_track(
    title: str,
    reward_xp: int,
    start_wkt: str,
    end_wkt: str,
    description: str | None = None,
    route_wkt: str | None = None,
    distance_meters: float | None = None,
    duration: int | None = None,
) -> Track:
    """Create and persist a new track in the database.

    Args:
        title: Display name of the track.
        start_wkt: WKT string for the start point, e.g. "POINT(6.129 45.899)".
        end_wkt: WKT string for the end point, e.g. "POINT(6.133 45.902)".
        description: Optional track description.
        route_wkt: Optional WKT LineString for the full route geometry.
        distance_meters: Total distance in meters.
        duration: Estimated duration in minutes.

    Returns:
        The newly created Track instance with assigned database ID.
    """
    track = Track(
        title=title,
        description=description,
        reward_xp=reward_xp,
        start_point=WKTElement(start_wkt, srid=4326),
        end_point=WKTElement(end_wkt, srid=4326),
        route_geometry=WKTElement(route_wkt, srid=4326) if route_wkt else None,
        distance_meters=distance_meters,
        estimated_duration_minutes=duration,
    )

    with SessionLocal() as session:
        session.add(track)
        session.commit()
        session.refresh(track)
        return track


# ============================================================================
# READ
# ============================================================================

def get_track_by_id(track_id: int) -> Track | None:
    """Retrieve a single track by its primary key.

    Args:
        track_id: The unique identifier of the track.

    Returns:
        The Track instance if found, None otherwise.
    """
    with SessionLocal() as session:
        return session.get(Track, track_id)


def get_all_tracks(skip: int = 0, limit: int = 100) -> list[Track]:
    """Retrieve a paginated list of tracks.

    Args:
        skip: Number of records to skip (offset).
        limit: Maximum number of records to return.

    Returns:
        A list of Track instances.
    """
    with SessionLocal() as session:
        stmt = select(Track).offset(skip).limit(limit)
        return list(session.scalars(stmt).all())


# ============================================================================
# UPDATE
# ============================================================================

def update_track(
    track_id: int,
    title: str | None = None,
    description: str | None = None,
    reward_xp: int | None = None,
    start_wkt: str | None = None,
    end_wkt: str | None = None,
    route_wkt: str | None = None,
    distance_meters: float | None = None,
    duration: int | None = None,
) -> Track | None:
    """Update fields of an existing track.

    Args:
        track_id: Unique identifier of the track to update.
        title: New title if provided.
        description: New description if provided.
        start_wkt: New start point as WKT if provided.
        end_wkt: New end point as WKT if provided.
        route_wkt: New route LineString as WKT if provided.
        distance_meters: New distance in meters if provided.
        duration: New duration in minutes if provided.

    Returns:
        The updated Track instance, or None if the record does not exist.
    """
    with SessionLocal() as session:
        track = session.get(Track, track_id)
        if track is None:
            return None

        if title is not None:
            track.title = title
        if description is not None:
            track.description = description
        if reward_xp is not None:
            track.reward_xp = reward_xp
        if start_wkt is not None:
            track.start_point = WKTElement(start_wkt, srid=4326)
        if end_wkt is not None:
            track.end_point = WKTElement(end_wkt, srid=4326)
        if route_wkt is not None:
            track.route_geometry = WKTElement(route_wkt, srid=4326)
        if distance_meters is not None:
            track.distance_meters = distance_meters
        if duration is not None:
            track.estimated_duration_minutes = duration

        session.commit()
        session.refresh(track)
        return track


# ============================================================================
# DELETE
# ============================================================================

def delete_track(track_id: int) -> bool:
    """Delete a track by its primary key.

    Args:
        track_id: Unique identifier of the track to delete.

    Returns:
        True if the track was deleted, False if it was not found.
    """
    with SessionLocal() as session:
        track = session.get(Track, track_id)
        if track is None:
            return False

        session.delete(track)
        session.commit()
        return True