from datetime import datetime

from pydantic import BaseModel, ConfigDict,EmailStr, Field
from fastapi import APIRouter,HTTPException,Response,status,Depends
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
    password: str = Field(min_length=8, max_length=64, description="Mot de passe robuste (min 8 caractères)")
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
    """Récupère le profil du joueur actuellement connecté."""
    return current_user


@router.patch("/users/me", response_model=UserResponse, status_code=status.HTTP_200_OK)
def update_my_profile(
    user_data: UserUpdate,
    current_user: User = Depends(get_current_user),
):
    """Met à jour partiellement le profil du joueur connecté."""
    update_dict = user_data.model_dump(exclude_unset=True)

    if not update_dict:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Aucune donnée fournie pour la mise à jour.",
        )

    try:
        user = update_user(id=current_user.id, **update_dict)
    except IntegrityError:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Ce nom d'utilisateur ou cet email est déjà utilisé.",
        )

    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Utilisateur introuvable.",
        )

    return user


@router.delete("/users/me", status_code=status.HTTP_204_NO_CONTENT)
def remove_my_account(current_user: User = Depends(get_current_user)):
    """Supprime définitivement le compte du joueur connecté."""
    is_deleted = delete_user(current_user.id)
    if not is_deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Utilisateur introuvable.",
        )
    return None
@router.get("/users/me/achievements", response_model=list[AchievementResponse])
def read_my_achievements(
    current_user: User = Depends(get_current_user),
):
    """Renvoie la liste complète des succès débloqués avec leurs dates."""
    return get_user_achievements(user_id=current_user.id)


@router.get("/users/me/achievements/ids", response_model=AchievementIdsResponse)
def read_my_achievement_ids(
    current_user: User = Depends(get_current_user),
):
    """Renvoie uniquement les identifiants uniques (payload léger pour Flutter)."""
    ids = get_user_achievement_ids(user_id=current_user.id)
    return AchievementIdsResponse(unlocked_ids=ids)


@router.get("/users/{id}", response_model=UserPublicResponse, status_code=status.HTTP_200_OK)
def get_public_profile(id: int):
    """Consulte le profil public d'un autre joueur (sans email)."""
    user = select_user(id)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Utilisateur introuvable.",
        )
    return user


