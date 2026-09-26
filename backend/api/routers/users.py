from pydantic import BaseModel
from fastapi import APIRouter,HTTPException,Response,status
from db.crud.crudUsers import (
    add_user,
    delete_user,
    select_user,
    update_user,
)



router = APIRouter(tags=["Users"])


class UserCreate(BaseModel):
    username: str
    xp: int | None = None
    level: int | None = None

class UserUpdate(BaseModel):
    username: str | None = None
    xp: int | None = None
    level: int | None = None

class UserResponse(BaseModel):
    id: int
    username: str
    xp: int
    level: int

    model_config = {"from_attributes": True}

@router.get("/user/{id}",response_model=UserResponse,status_code=status.HTTP_200_OK,)
def get_user(id: int):
    """Get user profile by ID."""
    user = select_user(id)
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="User not found"
        )
    return user


@router.post("/user",response_model=UserResponse,status_code=status.HTTP_201_CREATED,)
def create_user(user_data: UserCreate):
    """Create a new user."""
    user = add_user(
        username=user_data.username,
        xp=user_data.xp,
        level=user_data.level,
    )
    if not user:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Failed to create user",
        )
    return user


@router.put("/user/{id}",response_model=UserResponse,status_code=status.HTTP_200_OK)
def update_user_profile(id: int, user_data: UserUpdate):
    """Update existing user fields."""
    user = update_user(
        id=id,
        username=user_data.username,
        xp=user_data.xp,
        level=user_data.level,
    )
    if not user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="User not found"
        )
    return user


@router.delete("/user/{id}",status_code=status.HTTP_204_NO_CONTENT)
def remove_user(id: int):
    """Delete a user by ID."""
    is_deleted = delete_user(id)
    if not is_deleted:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND, detail="User not found"
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)



