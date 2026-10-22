from fastapi import APIRouter, HTTPException, status
from pydantic import BaseModel, EmailStr
from api.routers.users import UserCreate, UserResponse
from api.utils.security import hash_password,verify_password, create_access_token
from db.crud.crudUsers import select_user_by_email_or_username, add_user,select_user_by_email



class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class TokenResponse(BaseModel):
    id:int
    access_token: str
    token_type: str = "bearer"



router = APIRouter(tags=["Auth"])

@router.post("/auth/register", response_model=UserResponse, status_code=status.HTTP_201_CREATED)
def register(user_data: UserCreate):
    existing = select_user_by_email_or_username(
        email=user_data.email,
        username=user_data.username,
    )
    if existing:
        if existing.email.lower() == user_data.email.lower():
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail="Un compte avec cette adresse email existe déjà.",
            )
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Ce nom d'utilisateur est déjà utilisé.",
        )

    hashed_password = hash_password(user_data.password)

    return add_user(
        username=user_data.username,
        email=user_data.email,
        password_hash=hashed_password,
    )

@router.post(
    "/auth/login",
    response_model=TokenResponse,
    status_code=status.HTTP_200_OK,
)
def login(credentials: LoginRequest):
    # 1. Rechercher l'utilisateur par son email
    user = select_user_by_email(credentials.email)

    # 2. Vérification unifiée : protège contre l'énumération d'utilisateurs
    if not user or not verify_password(credentials.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Identifiants invalides (email ou mot de passe incorrect).",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # 3. Créer le JWT avec l'ID utilisateur comme identifiant de sujet ('sub')
    token_payload = {
        "sub": str(user.id),
        "email": user.email,
        "username": user.username,
    }
    token = create_access_token(data=token_payload)

    return TokenResponse(id=user.id,access_token=token)