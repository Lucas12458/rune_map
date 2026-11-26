import sys
from pathlib import Path
import gpxpy
from geoalchemy2.elements import WKTElement
from sqlalchemy.orm import Session

from db.core.database import SessionLocal
from db.models.tracks import Track
from db.models.pointsOfInterest import PointOfInterest
from api.utils.geometry_utils import linestring_to_wkt, point_to_wkt


def import_gpx_track(
    file_path: str,
    title_fr: str,
    description_fr: str,
    estimated_duration_minutes: int | None = None,
) -> None:
    """Parse a GPX file and insert it into PostGIS as a Track with its waypoints."""
    path = Path(file_path)
    if not path.exists():
        print(f"File not found: {file_path}", file=sys.stderr)
        return

    with open(path, "r", encoding="utf-8") as gpx_file:
        gpx = gpxpy.parse(gpx_file)

    # 1. Extract coordinates [[longitude, latitude], ...]
    coordinates: list[list[float]] = []
    for track in gpx.tracks:
        for segment in track.segments:
            for point in segment.points:
                # PostGIS / GeoJSON convention: [longitude, latitude]
                coordinates.append([float(point.longitude), float(point.latitude)])

    if len(coordinates) < 2:
        print("GPX must contain at least 2 points to form a LineString.", file=sys.stderr)
        return

    start_coord = coordinates[0]
    end_coord = coordinates[-1]
    
    # Calculate length using gpxpy's geodesic distance calculation
    distance_meters = round(gpx.length_2d(), 2)

    # Format into PostGIS WKT
    start_wkt = WKTElement(point_to_wkt(start_coord), srid=4326)
    end_wkt = WKTElement(point_to_wkt(end_coord), srid=4326)
    route_wkt = WKTElement(linestring_to_wkt(coordinates), srid=4326)


    # XP
    reward_xp = distance_meters // 10  # Example: 1 XP per 10 meters

    session: Session = SessionLocal()
    try:
        new_track = Track(
            title=title_fr,
            description=description_fr,
            start_point=start_wkt,
            end_point=end_wkt,
            route_geometry=route_wkt,
            distance_meters=distance_meters,
            estimated_duration_minutes=estimated_duration_minutes,
            reward_xp=reward_xp,
        )
        session.add(new_track)
        session.flush()

        # 2. Extract waypoints as POIs if present in the GPX
        for waypoint in gpx.waypoints:
            poi_position = WKTElement(
                point_to_wkt([float(waypoint.longitude), float(waypoint.latitude)]),
                srid=4326,
            )
            poi = PointOfInterest(
                name=waypoint.name or "Point d'intérêt",
                type="checkpoint",
                description=waypoint.description or "Point remarquable du parcours.",
                position=poi_position,
            )
            session.add(poi)

        session.commit()
        print(
            f"Successfully imported '{title_fr}': "
            f"{len(coordinates)} points, {distance_meters} m."
        )

    except Exception as exc:
        session.rollback()
        print(f"Error saving GPX track to database: {exc}", file=sys.stderr)
    finally:
        session.close()


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python import_gpx.py <fichier.gpx> <titre> [description] [duree_minutes]")
        sys.exit(1)

    import_gpx_track(
        file_path=sys.argv[1],
        title_fr=sys.argv[2],
        description_fr=sys.argv[3] if len(sys.argv) > 3 else "Parcours importé depuis un fichier GPX.",
        estimated_duration_minutes=int(sys.argv[4]) if len(sys.argv) > 4 else None,
    )