from geoalchemy2 import WKTElement
from geoalchemy2.functions import ST_DWithin, ST_MakePoint, ST_SetSRID
from sqlalchemy import select

from db.core.database import SessionLocal
from db.models.pointsOfInterest import PointOfInterest


# ============================================================================
# CREATE
# ============================================================================

def add_poi(
    name: str,
    type: str,
    position: str,
    description: str | None = None,
) -> PointOfInterest:
    """Create and persist a new point of interest.

    Args:
        name: Name of the POI.
        type: Category (e.g., 'monster', 'npc', 'chest').
        position: WKT string for the location, e.g. "POINT(6.129 45.899)".
        description: Optional details about the POI.

    Returns:
        The newly created PointOfInterest instance.
    """
    poi = PointOfInterest(
        name=name,
        type=type,
        position=WKTElement(position, srid=4326),
        description=description,
    )
    with SessionLocal() as session:
        session.add(poi)
        session.commit()
        session.refresh(poi)
        return poi


# ============================================================================
# READ
# ============================================================================

def get_poi_by_id(poi_id: int) -> PointOfInterest | None:
    """Retrieve a single POI by its primary key.

    Args:
        poi_id: The unique identifier of the POI.

    Returns:
        The PointOfInterest instance if found, None otherwise.
    """
    with SessionLocal() as session:
        return session.get(PointOfInterest, poi_id)


def get_all_pois(skip: int = 0, limit: int = 100) -> list[PointOfInterest]:
    """Retrieve a paginated list of all points of interest.

    Args:
        skip: Number of records to skip.
        limit: Maximum number of records to return.

    Returns:
        A list of PointOfInterest instances.
    """
    with SessionLocal() as session:
        stmt = select(PointOfInterest).offset(skip).limit(limit)
        return list(session.scalars(stmt).all())


def get_nearby_pois(
    longitude: float,
    latitude: float,
    radius_meters: float = 500.0,
) -> list[PointOfInterest]:
    """Retrieve all POIs located within a given radius around coordinates.

    Args:
        longitude: User longitude in WGS 84 (EPSG:4326).
        latitude: User latitude in WGS 84 (EPSG:4326).
        radius_meters: Search radius in meters (defaults to 500m).

    Returns:
        A list of PointOfInterest instances within range.
    """
    user_location = ST_SetSRID(ST_MakePoint(longitude, latitude), 4326)

    with SessionLocal() as session:
        stmt = select(PointOfInterest).where(
            ST_DWithin(PointOfInterest.position, user_location, radius_meters)
        )
        return list(session.scalars(stmt).all())


# ============================================================================
# UPDATE
# ============================================================================

def update_poi(
    poi_id: int,
    name: str | None = None,
    type: str | None = None,
    position: str | None = None,
    description: str | None = None,
) -> PointOfInterest | None:
    """Update fields of an existing point of interest.

    Args:
        poi_id: Unique identifier of the POI to update.
        name: New name if provided.
        type: New type/category if provided.
        position: New WKT position if provided.
        description: New description if provided.

    Returns:
        The updated PointOfInterest instance, or None if not found.
    """
    with SessionLocal() as session:
        poi = session.get(PointOfInterest, poi_id)
        if poi is None:
            return None

        if name is not None:
            poi.name = name
        if type is not None:
            poi.type = type
        if position is not None:
            poi.position = WKTElement(position, srid=4326)
        if description is not None:
            poi.description = description

        session.commit()
        session.refresh(poi)
        return poi


# ============================================================================
# DELETE
# ============================================================================

def delete_poi(poi_id: int) -> bool:
    """Delete a point of interest by its primary key.

    Args:
        poi_id: Unique identifier of the POI to delete.

    Returns:
        True if the record was deleted, False if it was not found.
    """
    with SessionLocal() as session:
        poi = session.get(PointOfInterest, poi_id)
        if poi is None:
            return False

        session.delete(poi)
        session.commit()
        return True