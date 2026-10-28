from __future__ import annotations

from typing import TYPE_CHECKING
from sqlalchemy import String,Integer
from sqlalchemy.orm import Mapped, mapped_column,relationship
from db.core.database import Base

if TYPE_CHECKING:
    from db.models.userTrackProgression import UserTrackProgression
    from db.models.userPoiInteractions import UserPoiInteraction

class User(Base):
    __tablename__ = "users"
    
    id: Mapped[int] = mapped_column(primary_key=True)
    username: Mapped[str] = mapped_column(String(100))
    email: Mapped[str] = mapped_column(String(255), unique=True, index=True, nullable=False)
    password_hash: Mapped[str]= mapped_column(String(255), nullable=False)
    xp: Mapped[int] = mapped_column(Integer)
    level: Mapped[int] = mapped_column(Integer)

    progressions: Mapped[list[UserTrackProgression]] = relationship("UserTrackProgression",back_populates="user", cascade="all, delete-orphan")
    achievements = relationship("UserAchievement", back_populates="user", cascade="all, delete-orphan")
    poi_interactions: Mapped[list[UserPoiInteraction]] = relationship("UserPoiInteraction",back_populates="user", cascade="all, delete-orphan")