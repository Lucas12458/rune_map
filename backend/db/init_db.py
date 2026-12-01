import sys
from sqlalchemy import text

from db.core.database import Base, engine

# Import all models here so that Base.metadata is aware of every table schema
# before create_all is called.
from db.models.users import User  # noqa: F401
from db.models.tracks import Track  # noqa: F401
from db.models.pointsOfInterest import PointOfInterest  # noqa: F401
from db.models.trackPois import TrackPoi  # noqa: F401
from db.models.userPoiInteractions import UserPoiInteraction  # noqa: F401
from db.models.userTrackProgression import UserTrackProgression  # noqa: F401
from db.models.userAchievement import UserAchievement  # noqa: F401
from db.models.userStats import UserStats  # noqa: F401

def init_database() -> None:
    """Initialize PostGIS extension and create all database tables."""
    print("Connecting to the database...")
    try:
        with engine.connect() as connection:
            # Enable PostGIS extension if it does not already exist
            print("Ensuring PostGIS extension is enabled...")
            connection.execute(text("CREATE EXTENSION IF NOT EXISTS postgis;"))
            connection.commit()

        # Create all tables registered in SQLAlchemy metadata
        print("Creating tables...")
        Base.metadata.create_all(bind=engine)
        print("All tables and extensions were initialized successfully.")

    except Exception as exc:
        print(f"Error during database initialization: {exc}", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    init_database()