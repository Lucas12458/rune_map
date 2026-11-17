from datetime import datetime, timezone

from pydantic import BaseModel, ConfigDict, EmailStr, Field
from fastapi import APIRouter, HTTPException, Response, status, Depends
from sqlalchemy.exc import IntegrityError
from api.utils.security import get_current_user
from db.crud.crudUserAchievement import (
    bulk_unlock_achievements,
    delete_user_achievement,
    get_user_achievement,
    get_user_achievement_ids,
    get_user_achievements,
    has_unlocked_achievement,
    unlock_achievement,
)
from db.models.users import User

from db.crud.crudUsers import (
    add_user,
    delete_user,
    select_user,
    update_user,
)


class UserCreate(BaseModel):
    username: str
    email: EmailStr
    password: str = Field(min_length=8, max_length=64, description="Strong password (min 8 characters)")
    xp: int | None = None
    level: int | None = None


class UserUpdate(BaseModel):
    username: str | None = Field(default=None, min_length=3, max_length=30)
    email: EmailStr | None = None
    xp: int | None = Field(default=None, ge=0)
    level: int | None = Field(default=None, ge=1)


class UserResponse(BaseModel):
    id: int
    username: str
    email: EmailStr
    xp: int
    level: int

    model_config = {"from_attributes": True}


class UserPublicResponse(BaseModel):
    id: int
    username: str
    xp: int
    level: int

    model_config = {"from_attributes": True}


class AchievementUnlock(BaseModel):
    """Payload to unlock a single achievement."""

    achievement_id: str
    unlocked_at: datetime | None = None


class AchievementBulkUnlock(BaseModel):
    """Payload to bulk unlock multiple achievements."""

    achievements: list[AchievementUnlock]


class AchievementResponse(BaseModel):
    id: int
    achievement_id: str
    unlocked_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AchievementIdsResponse(BaseModel):
    unlocked_ids: list[str]


class AchievementCheckResponse(BaseModel):
    achievement_id: str
    unlocked: bool


router = APIRouter(tags=["Users"])


# ============================================================================
# CURRENT USER PROFILE (ME)
# ============================================================================

@router.get("/users/me", response_model=UserResponse, status_code=status.HTTP_200_OK)
def get_my_profile(current_user: User = Depends(get_current_user)):
    """Retrieve the profile of the currently authenticated player."""
    return current_user


@router.patch("/users/me", response_model=UserResponse, status_code=status.HTTP_200_OK)
def update_my_profile(
    user_data: UserUpdate,
    current_user: User = Depends(get_current_user),
):
    """Partially update the authenticated player's profile."""
    update_dict = user_data.model_dump(exclude_unset=True)

    if not update_dict:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="No data provided for update.",
        )

    try:
        user = update_user(id=current_user.id, **update_dict)
    except IntegrityError:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This username or email is already in use.",
        )

    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found.",
        )

    return user


@router.delete("/users/me", status_code=status.HTTP_204_NO_CONTENT)
def remove_my_account(current_user: User = Depends(get_current_user)):
    """Permanently delete the authenticated player's account."""
    is_deleted = delete_user(current_user.id)
    if not is_deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found.",
        )
    return None


# ============================================================================
# CURRENT USER ACHIEVEMENTS (ME)
# ============================================================================

@router.post(
    "/users/me/achievements",
    response_model=AchievementResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Unlock an achievement for current user",
)
def unlock_my_achievement(
    payload: AchievementUnlock,
    current_user: User = Depends(get_current_user),
):
    """Unlock an achievement for the authenticated player."""
    achievement = unlock_achievement(
        user_id=current_user.id,
        achievement_id=payload.achievement_id,
        unlocked_at=payload.unlocked_at,
    )
    return achievement


@router.post(
    "/users/me/achievements/bulk",
    response_model=list[AchievementResponse],
    status_code=status.HTTP_201_CREATED,
    summary="Bulk unlock achievements for current user",
)
def bulk_unlock_my_achievements(
    payload: AchievementBulkUnlock,
    current_user: User = Depends(get_current_user),
):
    """Bulk unlock multiple achievements for the authenticated player."""
    now = datetime.now(timezone.utc)
    tuples = [
        (item.achievement_id, item.unlocked_at or now)
        for item in payload.achievements
    ]
    return bulk_unlock_achievements(
        user_id=current_user.id,
        achievements_data=tuples,
    )


@router.get(
    "/users/me/achievements",
    response_model=list[AchievementResponse],
    status_code=status.HTTP_200_OK,
    summary="List all unlocked achievements for current user",
)
def read_my_achievements(
    current_user: User = Depends(get_current_user),
):
    """Return the complete list of unlocked achievements with their unlock timestamps."""
    return get_user_achievements(user_id=current_user.id)


@router.get(
    "/users/me/achievements/ids",
    response_model=AchievementIdsResponse,
    status_code=status.HTTP_200_OK,
    summary="List unlocked achievement IDs for current user",
)
def read_my_achievement_ids(
    current_user: User = Depends(get_current_user),
):
    """Return only unique unlocked achievement identifiers (lightweight payload for client)."""
    ids = get_user_achievement_ids(user_id=current_user.id)
    return AchievementIdsResponse(unlocked_ids=ids)


@router.get(
    "/users/me/achievements/{achievement_id}",
    response_model=AchievementResponse,
    status_code=status.HTTP_200_OK,
    summary="Get details of a specific unlocked achievement",
)
def read_my_achievement(
    achievement_id: str,
    current_user: User = Depends(get_current_user),
):
    """Retrieve details of a specific unlocked achievement for the authenticated player."""
    achievement = get_user_achievement(
        user_id=current_user.id,
        achievement_id=achievement_id,
    )
    if achievement is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Achievement not unlocked.",
        )
    return achievement


@router.get(
    "/users/me/achievements/{achievement_id}/check",
    response_model=AchievementCheckResponse,
    status_code=status.HTTP_200_OK,
    summary="Check if an achievement is unlocked",
)
def check_my_achievement(
    achievement_id: str,
    current_user: User = Depends(get_current_user),
):
    """Check whether the authenticated player has unlocked a specific achievement."""
    unlocked = has_unlocked_achievement(
        user_id=current_user.id,
        achievement_id=achievement_id,
    )
    return AchievementCheckResponse(
        achievement_id=achievement_id,
        unlocked=unlocked,
    )


@router.delete(
    "/users/me/achievements/{achievement_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete an unlocked achievement record",
)
def remove_my_achievement(
    achievement_id: str,
    current_user: User = Depends(get_current_user),
):
    """Delete an unlocked achievement record for the authenticated player."""
    deleted = delete_user_achievement(
        user_id=current_user.id,
        achievement_id=achievement_id,
    )
    if not deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Achievement not found.",
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ============================================================================
# PUBLIC USER PROFILES & ACHIEVEMENTS
# ============================================================================

@router.get("/users/{id}", response_model=UserPublicResponse, status_code=status.HTTP_200_OK)
def get_public_profile(id: int):
    """Retrieve the public profile of another player (without email)."""
    user = select_user(id)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found.",
        )
    return user


@router.get(
    "/users/{id}/achievements",
    response_model=list[AchievementResponse],
    status_code=status.HTTP_200_OK,
    summary="List unlocked achievements for a specific player",
)
def read_user_achievements(id: int):
    """Retrieve the list of unlocked achievements for a specific player."""
    user = select_user(id)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found.",
        )
    return get_user_achievements(user_id=id)
