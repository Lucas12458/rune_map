from datetime import datetime
from fastapi import APIRouter, Depends, HTTPException,status
from pydantic import BaseModel, Field
from sqlalchemy import select

from api.utils.security import get_current_user
from db.core.database import SessionLocal
from db.crud.crudUserAchievement import bulk_unlock_achievements
from db.crud.crudUserTrackProgression import create_track_progression
from db.models.users import User

class SessionSyncItem(BaseModel):
    track_id: int
    completed: bool
    duration_seconds: int = Field(ge=0)
    distance_meters: float = Field(ge=0.0)
    pellets_collected: int = Field(default=0, ge=0)
    xp_earned: int = Field(default=0, ge=0)
    completed_at: datetime

class AchievementSyncItem(BaseModel):
    achievement_id: str
    unlocked_at: datetime

class SyncPayload(BaseModel):
    sessions: list[SessionSyncItem] = []
    achievements: list[AchievementSyncItem] = []

class SyncResponse(BaseModel):
    synced_sessions: int
    synced_achievements: int
    total_xp: int


router = APIRouter(tags=["sync"])


@router.post("/sync", response_model=SyncResponse)
def sync_player_data(
    payload: SyncPayload,
    current_user: User = Depends(get_current_user),
):
    """Enregistre les parcours et succès hors-ligne et met à jour l'XP globale."""
    try:
        # 1. Enregistrement des sessions de parcours
        sessions_added = 0
        total_xp_from_sessions = 0

        for session_item in payload.sessions:
            create_track_progression(
                user_id=current_user.id,
                track_id=session_item.track_id,
                duration_seconds=session_item.duration_seconds,
                distance_meters=session_item.distance_meters,
                pellets_collected=session_item.pellets_collected,
                xp_earned=session_item.xp_earned,
                completed=session_item.completed,
                completed_at=session_item.completed_at,
            )
            total_xp_from_sessions += session_item.xp_earned
            sessions_added += 1

        # 2. Déblocage groupé des succès (les doublons sont filtrés par bulk_unlock_achievements)
        achievements_tuples = [
            (a.achievement_id, a.unlocked_at) for a in payload.achievements
        ]
        new_achievements = bulk_unlock_achievements(
            user_id=current_user.id,
            achievements_data=achievements_tuples,
        )

        # 3. Mise à jour de l'XP sur le profil utilisateur
        updated_total_xp = current_user.xp
        if total_xp_from_sessions > 0:
            with SessionLocal() as session:
                stmt = select(User).where(User.id == current_user.id)
                user_db = session.scalars(stmt).first()
                if user_db is not None:
                    user_db.xp += total_xp_from_sessions
                    session.commit()
                    updated_total_xp = user_db.xp
        else:
            with SessionLocal() as session:
                stmt = select(User.xp).where(User.id == current_user.id)
                val = session.scalars(stmt).first()
                if val is not None:
                    updated_total_xp = val

        return SyncResponse(
            synced_sessions=sessions_added,
            synced_achievements=len(new_achievements),
            total_xp=updated_total_xp,
        )

    except Exception as e:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail=f"Erreur durant la synchronisation : {str(e)}",
        )    