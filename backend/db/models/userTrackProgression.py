from __future__ import annotations

from typing import TYPE_CHECKING
from datetime import datetime
from sqlalchemy import String,Integer,Text,ForeignKey,Boolean,TIMESTAMP,UniqueConstraint,func
from sqlalchemy.orm import Mapped, mapped_column,relationship
from db.core.database import Base


if TYPE_CHECKING:
    from db.models.users import User
    from db.models.tracks import Track


class UserTrackProgression(Base):
    __tablename__ = "user_track_progressions"

    __table_args__ = (
        UniqueConstraint("user_id", "track_id", name="unique_user_track"),
    )

    id: Mapped[int] = mapped_column(primary_key=True)

    is_completed: Mapped[bool] = mapped_column(Boolean)
    
    started_at: Mapped[datetime] = mapped_column(
        TIMESTAMP, server_default=func.now(), nullable=False
    )

    user_id: Mapped[int] = mapped_column(
        ForeignKey("users.id", ondelete="CASCADE"), nullable=False
    )
    track_id: Mapped[int] = mapped_column(
        ForeignKey("tracks.id", ondelete="CASCADE"), nullable=False
    )

    user: Mapped[User] = relationship(back_populates="progressions")
    track: Mapped[Track] = relationship(back_populates="user_progressions")
