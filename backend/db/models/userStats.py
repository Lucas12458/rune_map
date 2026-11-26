from datetime import datetime, timezone
from sqlalchemy import Integer, Float, DateTime, ForeignKey
from sqlalchemy.orm import Mapped, mapped_column
from db.core.database import Base


class UserStats(Base):
    __tablename__ = "user_stats"

    user_id: Mapped[int] = mapped_column(
        Integer,
        ForeignKey("users.id", ondelete="CASCADE"),
        primary_key=True,
    )
    total_completed_tracks: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    total_distance_meters: Mapped[float] = mapped_column(Float, default=0.0, nullable=False)
    total_pellets_eaten: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    total_enemies_killed: Mapped[int] = mapped_column(Integer, default=0, nullable=False)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )