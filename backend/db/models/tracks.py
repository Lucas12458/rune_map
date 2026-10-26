from __future__ import annotations

from typing import TYPE_CHECKING
from datetime import datetime
from sqlalchemy import String,Integer,Text,Float,TIMESTAMP,func
from sqlalchemy.orm import Mapped, mapped_column,relationship
from geoalchemy2 import Geography,WKBElement,WKTElement
from db.core.database import Base

if TYPE_CHECKING:
    from db.models.userTrackProgression import UserTrackProgression

class Track(Base):
    __tablename__ = "tracks"

    id: Mapped[int] = mapped_column(primary_key=True, index=True)
    title: Mapped[str] = mapped_column(String(150), nullable=False)
    description: Mapped[str | None] = mapped_column(Text, nullable=True)

    reward_xp: Mapped[int] = mapped_column(Integer, nullable=False, default=100)

    start_point: Mapped[WKBElement | WKTElement] = mapped_column(
        Geography(geometry_type="POINT", srid=4326),
        nullable=False,
    )
    end_point: Mapped[WKBElement | WKTElement] = mapped_column(
        Geography(geometry_type="POINT", srid=4326),
        nullable=False,
    )
    route_geometry: Mapped[WKBElement | WKTElement | None] = mapped_column(
        Geography(geometry_type="LINESTRING", srid=4326),
        nullable=True,
    )

    distance_meters: Mapped[float | None] = mapped_column(Float, nullable=True)
    
    estimated_duration_minutes: Mapped[int | None] = mapped_column(Integer, nullable=True)

    created_at: Mapped[datetime] = mapped_column(
        TIMESTAMP,
        server_default=func.now(),
        nullable=False,
    )

    user_progressions: Mapped[list["UserTrackProgression"]] = relationship(
    back_populates="track", cascade="all, delete-orphan"
)


