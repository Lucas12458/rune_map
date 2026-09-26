from __future__ import annotations

from typing import TYPE_CHECKING
from datetime import datetime
from sqlalchemy import String,Integer,Text,ForeignKey,Boolean,TIMESTAMP,UniqueConstraint,func
from sqlalchemy.orm import Mapped, mapped_column,relationship
from db.core.database import Base

if TYPE_CHECKING:
    from db.models.users import User
    from db.models.pointsOfInterest import PointOfInterest


class UserPoiInteraction(Base):
    __tablename__ = "user_poi_interactions"

    __table_args__ = (
        UniqueConstraint("user_id", "poi_id", name="unique_user_poi_interaction"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)

    user_id: Mapped[int] = mapped_column(
            ForeignKey("users.id", ondelete="CASCADE"), nullable=False
        )

    poi_id: Mapped[int] = mapped_column(
            ForeignKey("points_of_interest.id", ondelete="CASCADE"), nullable=False
        )
    
    last_interacted_at: Mapped[datetime] = mapped_column(
        TIMESTAMP, server_default=func.now(), nullable=False
    )

    interaction_count: Mapped[int] = mapped_column(Integer,default=1)

    user: Mapped[User] = relationship("User", back_populates="poi_interactions")
    poi: Mapped[PointOfInterest] = relationship("PointOfInterest", back_populates="interactions")
