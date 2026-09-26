from sqlalchemy import String,Integer,ForeignKey
from sqlalchemy.orm import Mapped, mapped_column,relationship
from db.core.database import Base

class TrackPoi(Base):
    __tablename__ = "track_pois"

    track_id: Mapped[int] = mapped_column(Integer,ForeignKey("tracks.id", ondelete="CASCADE"),primary_key=True,)
    
    poi_id: Mapped[int] = mapped_column(Integer,ForeignKey("points_of_interest.id", ondelete="CASCADE"),primary_key=True,)
    
    step_order: Mapped[int] = mapped_column(Integer, default=0)





