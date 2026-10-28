from datetime import datetime

from pydantic import BaseModel, ConfigDict, EmailStr, Field
from fastapi import APIRouter, HTTPException, Response, status, Depends
from sqlalchemy.exc import IntegrityError
from api.utils.security import get_current_user
from db.crud.crudUserAchievement import get_user_achievement_ids, get_user_achievements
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

    model_config = {"from_attributes": True}


class UserPublicResponse(BaseModel):
    id: int
    username: str
    xp: int
    level: int

    model_config = {"from_attributes": True}


class AchievementResponse(BaseModel):
    id: int
    achievement_id: str
    unlocked_at: datetime

    model_config = ConfigDict(from_attributes=True)


class AchievementIdsResponse(BaseModel):
    unlocked_ids: list[str]


router = APIRouter(tags=["Users"])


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


@router.get("/users/me/achievements", response_model=list[AchievementResponse])
def read_my_achievements(
    current_user: User = Depends(get_current_user),
):
    """Return the complete list of unlocked achievements with their unlock timestamps."""
    return get_user_achievements(user_id=current_user.id)


@router.get("/users/me/achievements/ids", response_model=AchievementIdsResponse)
def read_my_achievement_ids(
    current_user: User = Depends(get_current_user),
):
    """Return only unique unlocked achievement identifiers (lightweight payload for client)."""
    ids = get_user_achievement_ids(user_id=current_user.id)
    return AchievementIdsResponse(unlocked_ids=ids)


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
