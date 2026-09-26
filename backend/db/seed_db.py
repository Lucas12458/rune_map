import sys
from datetime import datetime, timezone

from geoalchemy2.elements import WKTElement
from sqlalchemy.orm import Session

from db.core.database import SessionLocal
from db.models.pointsOfInterest import PointOfInterest
from db.models.trackPois import TrackPoi
from db.models.tracks import Track
from db.models.userPoiInteractions import UserPoiInteraction
from db.models.userTrackProgression import UserTrackProgression
from db.models.users import User


def seed_database() -> None:
    """Seed test data with French UI strings for end-user display."""
    session: Session = SessionLocal()

    try:
        print("Checking existing seed data...")
        existing_user = session.query(User).filter_by(username="Alexandre").first()
        if existing_user:
            print("Database already contains seed data. Aborting to avoid duplicates.")
            return

        print("Inserting test user...")
        user = User(username="Alexandre", xp=150, level=2)
        session.add(user)
        session.flush()

        # --------------------------------------------------------------------
        # 1. POINTS OF INTEREST (French UI content, EPSG:4326)
        # --------------------------------------------------------------------
        print("Inserting points of interest with French descriptions...")
        poi_petit_port = PointOfInterest(
            name="Petit Port",
            type="port",
            description="Port de plaisance pittoresque avec ses voiliers amarrés et sa promenade ombragée.",
            position=WKTElement("POINT(5.8863 45.6971)", srid=4326),
        )
        poi_esplanade = PointOfInterest(
            name="Esplanade du Lac",
            type="parc",
            description="Vaste parc arboré au bord de l'eau, idéal pour courir, pique-niquer et assister aux événements.",
            position=WKTElement("POINT(5.8858 45.7005)", srid=4326),
        )
        poi_grand_port = PointOfInterest(
            name="Grand Port",
            type="port",
            description="Cœur historique de la navigation sur le lac avec ses terrasses, ses embarcadères et son panorama alpin.",
            position=WKTElement("POINT(5.8851 45.7054)", srid=4326),
        )
        poi_corsuet_viewpoint = PointOfInterest(
            name="Belvédère de la Forêt de Corsuet",
            type="point_de_vue",
            description="Point de vue panoramique perché sous les pins, offrant un point de vue imprenable sur le lac et la Dent du Chat.",
            position=WKTElement("POINT(5.9015 45.7220)", srid=4326),
        )

        session.add_all([
            poi_petit_port,
            poi_esplanade,
            poi_grand_port,
            poi_corsuet_viewpoint,
        ])
        session.flush()

        # --------------------------------------------------------------------
        # 2. TRACKS (French UI titles & descriptions)
        # --------------------------------------------------------------------
        print("Inserting tracks with French descriptions...")

        # Track 1: Promenade piétonne entre les deux ports
        track_lakeside = Track(
            title="Promenade des Deux Ports",
            description="Parcours piétonnier plat et accessible longeant les rives du lac du Bourget entre le Petit et le Grand Port.",
            start_point=WKTElement("POINT(5.8863 45.6971)", srid=4326),
            end_point=WKTElement("POINT(5.8851 45.7054)", srid=4326),
            route_geometry=WKTElement(
                "LINESTRING("
                "5.8863 45.6971, "
                "5.8860 45.6990, "
                "5.8858 45.7005, "
                "5.8855 45.7025, "
                "5.8852 45.7040, "
                "5.8851 45.7054"
                ")",
                srid=4326,
            ),
            distance_meters=1050.0,
            estimated_duration_minutes=15,
        )

        # Track 2: Sentier nature dans les hauteurs
        track_forest = Track(
            title="Sentier des Crêtes de Corsuet",
            description="Boucle forestière ombragée avec un peu de dénivelé, idéale pour une marche sportive au milieu des pins.",
            start_point=WKTElement("POINT(5.8980 45.7180)", srid=4326),
            end_point=WKTElement("POINT(5.9030 45.7240)", srid=4326),
            route_geometry=WKTElement(
                "LINESTRING("
                "5.8980 45.7180, "
                "5.8995 45.7198, "
                "5.9015 45.7220, "
                "5.9030 45.7240"
                ")",
                srid=4326,
            ),
            distance_meters=1850.0,
            estimated_duration_minutes=35,
        )

        session.add_all([track_lakeside, track_forest])
        session.flush()

        # --------------------------------------------------------------------
        # 3. ASSOCIATIONS TRACK-POI
        # --------------------------------------------------------------------
        print("Associating checkpoints to tracks...")
        track_pois = [
            TrackPoi(track_id=track_lakeside.id, poi_id=poi_petit_port.id, step_order=1),
            TrackPoi(track_id=track_lakeside.id, poi_id=poi_esplanade.id, step_order=2),
            TrackPoi(track_id=track_lakeside.id, poi_id=poi_grand_port.id, step_order=3),
            TrackPoi(track_id=track_forest.id, poi_id=poi_corsuet_viewpoint.id, step_order=1),
        ]
        session.add_all(track_pois)

        # --------------------------------------------------------------------
        # 4. INITIAL GAME PROGRESSION & COOLDOWN
        # --------------------------------------------------------------------
        print("Setting up initial player state...")
        progression = UserTrackProgression(
            user_id=user.id,
            track_id=track_lakeside.id,
            is_completed=False,
            started_at=datetime.now(timezone.utc),
        )

        interaction = UserPoiInteraction(
            user_id=user.id,
            poi_id=poi_petit_port.id,
            last_interacted_at=datetime.now(timezone.utc),
            interaction_count=1,
        )

        session.add_all([progression, interaction])

        session.commit()
        print("Database successfully seeded with realistic localized data!")

    except Exception as exc:
        session.rollback()
        print(f"Error seeding database: {exc}", file=sys.stderr)
        sys.exit(1)
    finally:
        session.close()


if __name__ == "__main__":
    seed_database()