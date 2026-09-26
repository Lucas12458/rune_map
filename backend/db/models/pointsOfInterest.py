from __future__ import annotations

from typing import TYPE_CHECKING
from datetime import datetime
from sqlalchemy import String,Text,TIMESTAMP,func
from sqlalchemy.orm import Mapped, mapped_column,relationship
from geoalchemy2 import Geography,WKBElement,WKTElement
from db.core.database import Base

if TYPE_CHECKING:
    from db.models.userPoiInteractions import UserPoiInteraction

class PointOfInterest(Base):
    __tablename__ = "points_of_interest"

    id: Mapped[int] = mapped_column(primary_key=True)

    name: Mapped[str] = mapped_column(String(150))

    description: Mapped[str] = mapped_column(Text, nullable=True)

    type: Mapped[str] = mapped_column(String(30))

    position: Mapped[WKBElement | WKTElement] = mapped_column(
        Geography(geometry_type="POINT", srid=4326),
        nullable=False
    )

    created_at: Mapped[datetime] = mapped_column(
            TIMESTAMP,
            server_default=func.now(),
            nullable=False,
        )


    interactions: Mapped[list[UserPoiInteraction]] = relationship(back_populates="poi",cascade="all, delete-orphan")
    






