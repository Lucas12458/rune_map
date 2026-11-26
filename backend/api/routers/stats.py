from fastapi import APIRouter, Depends
from pydantic import BaseModel, Field
from api.utils.security import get_current_user
from db.crud.crudStats import get_or_create_user_stats, sync_user_stats

router = APIRouter(tags=["Stats"])


class StatsPayload(BaseModel):
    total_completed_tracks: int = Field(ge=0, default=0)
    total_distance_meters: float = Field(ge=0.0, default=0.0)
    total_pellets_eaten: int = Field(ge=0, default=0)
    total_enemies_killed: int = Field(ge=0, default=0)

    class Config:
        from_attributes = True


@router.get("/stats/me", response_model=StatsPayload)
def read_my_stats(current_user=Depends(get_current_user)):
    return get_or_create_user_stats(user_id=current_user.id)


@router.post("/stats/sync", response_model=StatsPayload)
def sync_my_stats(
    payload: StatsPayload,
    current_user=Depends(get_current_user),
):
    return sync_user_stats(
        user_id=current_user.id,
        total_completed_tracks=payload.total_completed_tracks,
        total_distance_meters=payload.total_distance_meters,
        total_pellets_eaten=payload.total_pellets_eaten,
        total_enemies_killed=payload.total_enemies_killed,
    )