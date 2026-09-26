from datetime import datetime
from pydantic import BaseModel, ConfigDict, Field
from datetime import datetime, timezone
from fastapi import APIRouter, HTTPException, Query, Response, status

from db.crud.crudUserPOIInteractions import (
    delete_user_poi_interaction,
    get_interactions_by_user,
    get_user_poi_interaction,
    is_poi_ready_for_user,
    record_poi_interaction,
)


class InteractionRequest(BaseModel):
    """Payload to trigger an interaction with a POI."""

    user_id: int
    poi_id: int


class InteractionResponse(BaseModel):
    """Details of a recorded user-POI interaction."""

    id: int
    user_id: int
    poi_id: int
    last_interacted_at: datetime
    interaction_count: int

    model_config = ConfigDict(from_attributes=True)


class CooldownStatusResponse(BaseModel):
    """Cooldown status check response for mobile clients."""

    user_id: int
    poi_id: int
    is_ready: bool
    remaining_seconds: int = Field(
        ...,
        description="Remaining seconds until the POI can be interacted with again.",
    )
    last_interacted_at: datetime | None = None




router = APIRouter(prefix="/interactions", tags=["User POI Interactions"])

DEFAULT_COOLDOWN_SECONDS = 300  # 5 minutes


@router.post(
    "",
    response_model=InteractionResponse,
    status_code=status.HTTP_200_OK,
    summary="Trigger or record a POI interaction",
)
def interact_with_poi(
    payload: InteractionRequest,
    cooldown_seconds: int = Query(
        DEFAULT_COOLDOWN_SECONDS,
        ge=0,
        description="Cooldown period in seconds.",
    ),
):
    """Trigger an interaction with a POI if off cooldown.

    Rejects with 429 TOO MANY REQUESTS if the cooldown is still active.
    """
    ready = is_poi_ready_for_user(
        user_id=payload.user_id,
        poi_id=payload.poi_id,
        cooldown_seconds=cooldown_seconds,
    )

    if not ready:
        interaction = get_user_poi_interaction(payload.user_id, payload.poi_id)
        last_time = (
            interaction.last_interacted_at
            if interaction
            else datetime.now(timezone.utc)
        )
        if last_time.tzinfo is None:
            last_time = last_time.replace(tzinfo=timezone.utc)

        elapsed = (datetime.now(timezone.utc) - last_time).total_seconds()
        remaining = max(0, int(cooldown_seconds - elapsed))

        raise HTTPException(
            status_code=status.HTTP_429_TOO_MANY_REQUESTS,
            detail={
                "message": "POI is currently on cooldown.",
                "remaining_seconds": remaining,
            },
        )

    return record_poi_interaction(user_id=payload.user_id, poi_id=payload.poi_id)


@router.get(
    "/status",
    response_model=CooldownStatusResponse,
    status_code=status.HTTP_200_OK,
    summary="Check POI cooldown status for a user",
)
def check_cooldown(
    user_id: int = Query(..., description="ID of the user"),
    poi_id: int = Query(..., description="ID of the target POI"),
    cooldown_seconds: int = Query(
        DEFAULT_COOLDOWN_SECONDS,
        ge=0,
        description="Cooldown duration to test against",
    ),
):
    """Check whether a POI can currently be interacted with and calculate remaining seconds."""
    interaction = get_user_poi_interaction(user_id=user_id, poi_id=poi_id)

    if interaction is None:
        return CooldownStatusResponse(
            user_id=user_id,
            poi_id=poi_id,
            is_ready=True,
            remaining_seconds=0,
            last_interacted_at=None,
        )

    last_time = interaction.last_interacted_at
    if last_time.tzinfo is None:
        last_time = last_time.replace(tzinfo=timezone.utc)

    elapsed = (datetime.now(timezone.utc) - last_time).total_seconds()
    remaining = max(0, int(cooldown_seconds - elapsed))

    return CooldownStatusResponse(
        user_id=user_id,
        poi_id=poi_id,
        is_ready=remaining == 0,
        remaining_seconds=remaining,
        last_interacted_at=interaction.last_interacted_at,
    )


@router.get(
    "/user/{user_id}",
    response_model=list[InteractionResponse],
    status_code=status.HTTP_200_OK,
    summary="Get user interaction history",
)
def list_user_interactions(
    user_id: int,
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
):
    """Retrieve interaction records for a specific user."""
    return get_interactions_by_user(user_id=user_id, skip=skip, limit=limit)


@router.delete(
    "",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete an interaction record",
)
def remove_interaction(
    user_id: int = Query(...),
    poi_id: int = Query(...),
):
    """Delete a user-POI interaction record."""
    deleted = delete_user_poi_interaction(user_id=user_id, poi_id=poi_id)
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Interaction record not found.",
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)