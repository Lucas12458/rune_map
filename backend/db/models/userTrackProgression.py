from datetime import datetime, timezone
from sqlalchemy import Column, Integer, Boolean, Float, String, DateTime, ForeignKey, UniqueConstraint
from sqlalchemy.orm import relationship
from db.core.database import Base

class UserTrackProgression(Base):
    __tablename__ = "user_track_progressions"

    id = Column(Integer, primary_key=True, index=True)
    user_id = Column(Integer, ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    track_id = Column(Integer, ForeignKey("tracks.id", ondelete="CASCADE"), nullable=False)
    completed = Column(Boolean, default=False, nullable=False)
    duration_seconds = Column(Integer, nullable=False)
    distance_meters = Column(Float, nullable=False)
    pellets_collected = Column(Integer, default=0, nullable=False)
    xp_earned = Column(Integer, default=0, nullable=False)
    completed_at = Column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc))

    user = relationship("User", back_populates="track_progressions")
    track = relationship("Track")