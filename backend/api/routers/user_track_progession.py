from datetime import datetime
from pydantic import BaseModel, ConfigDict
from fastapi import APIRouter, HTTPException, Query, Response, status

from db.crud.crudUserTrackProgression import (
    complete_track_progression,
    delete_track_progression,
    get_track_progression,
    get_user_progressions,
    start_track_progression,
    update_track_progression_status,
)




class TrackProgressionStart(BaseModel):
    """Payload to initiate or restart a track progression."""

    user_id: int
    track_id: int


class TrackProgressionUpdate(BaseModel):
    """Payload to update the completion status of an existing track."""

    is_completed: bool


class TrackProgressionResponse(BaseModel):
    """Details of a user's track progression."""

    id: int
    user_id: int
    track_id: int
    is_completed: bool
    started_at: datetime

    model_config = ConfigDict(from_attributes=True)




router = APIRouter(prefix="/progressions", tags=["User Track Progressions"])


@router.post(
    "/start",
    response_model=TrackProgressionResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Start or restart a track",
)
def start_track(payload: TrackProgressionStart):
    """Begin a track for a user or reset an existing progression."""
    return start_track_progression(
        user_id=payload.user_id,
        track_id=payload.track_id,
    )


@router.get(
    "/single",
    response_model=TrackProgressionResponse,
    status_code=status.HTTP_200_OK,
    summary="Get single progression state",
)
def retrieve_single_progression(
    user_id: int = Query(..., description="User ID"),
    track_id: int = Query(..., description="Track ID"),
):
    """Retrieve progression state for a specific user and track."""
    progression = get_track_progression(user_id=user_id, track_id=track_id)
    if progression is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Progression record not found for this track.",
        )
    return progression


@router.get(
    "/user/{user_id}",
    response_model=list[TrackProgressionResponse],
    status_code=status.HTTP_200_OK,
    summary="List all progressions for a user",
)
def list_user_progressions(
    user_id: int,
    completed_only: bool | None = Query(
        None,
        description="Filter: True for completed tracks, False for in-progress, omit for all.",
    ),
):
    """Retrieve all track progressions for a given user."""
    return get_user_progressions(user_id=user_id, completed_only=completed_only)


@router.patch(
    "/complete",
    response_model=TrackProgressionResponse,
    status_code=status.HTTP_200_OK,
    summary="Mark a track as completed",
)
def finish_track(
    user_id: int = Query(..., description="User ID"),
    track_id: int = Query(..., description="Track ID"),
):
    """Mark an active track progression as completed."""
    progression = complete_track_progression(user_id=user_id, track_id=track_id)
    if progression is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Progression not found. The user must start the track first.",
        )
    return progression


@router.put(
    "/status",
    response_model=TrackProgressionResponse,
    status_code=status.HTTP_200_OK,
    summary="Update progression status directly",
)
def set_progression_status(
    payload: TrackProgressionUpdate,
    user_id: int = Query(..., description="User ID"),
    track_id: int = Query(..., description="Track ID"),
    
):
    """Manually update the completion flag of a track."""
    progression = update_track_progression_status(
        user_id=user_id,
        track_id=track_id,
        is_completed=payload.is_completed,
    )
    if progression is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Progression record not found.",
        )
    return progression


@router.delete(
    "",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a track progression record",
)
def remove_track_progression(
    user_id: int = Query(..., description="User ID"),
    track_id: int = Query(..., description="Track ID"),
):
    """Delete a user's track progression."""
    deleted = delete_track_progression(user_id=user_id, track_id=track_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Progression record not found.",
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)