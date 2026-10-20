from datetime import datetime, timedelta, timezone
from dotenv import load_dotenv
from fastapi import Depends, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from jwt.exceptions import InvalidTokenError
from db.crud.crudUsers import select_user
from db.models.users import User
import bcrypt
import jwt
import os

load_dotenv() 

SECRET_KEY = os.getenv("SECRET_KEY")
ALGORITHM = os.getenv("ALGORITHM")
ACCESS_TOKEN_EXPIRE_MINUTES = os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES")

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/auth/login")


def get_current_user(token: str = Depends(oauth2_scheme)) -> User:
    """Extrait le token JWT, vérifie sa validité et retourne l'utilisateur courant."""
    credentials_exception = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Identifiants non valides ou session expirée.",
        headers={"WWW-Authenticate": "Bearer"},
    )

    try:
        # 1. Décodage et vérification de la signature et de l'expiration ('exp')
        payload = jwt.decode(token, SECRET_KEY, algorithms=[ALGORITHM])
        user_id_str: str | None = payload.get("sub")
        if user_id_str is None:
            raise credentials_exception
        user_id = int(user_id_str)
    except (InvalidTokenError, ValueError):
        # Couvre token expiré (ExpiredSignatureError), signature altérée ou payload corrompu
        raise credentials_exception

    # 2. Vérification que l'utilisateur existe toujours en base
    user = select_user(user_id)
    if user is None:
        raise credentials_exception

    return user



def hash_password(password: str) -> str:
    """Génère un sel et retourne l'empreinte bcrypt."""
    salt = bcrypt.gensalt()
    return bcrypt.hashpw(password.encode("utf-8"), salt).decode("utf-8")


import bcrypt

def verify_password(plain_password: str, hashed_password: str | bytes) -> bool:
    if isinstance(hashed_password, str):
        hashed_bytes = hashed_password.encode("utf-8")
    else:
        hashed_bytes = hashed_password

    return bcrypt.checkpw(
        plain_password.encode("utf-8"),
        hashed_bytes
    )


def create_access_token(data: dict, expires_delta: timedelta | None = None) -> str:
    """Encode un JWT avec date d'expiration."""
    to_encode = data.copy()
    if expires_delta:
        expire = datetime.now(timezone.utc) + expires_delta
    else:
        expire = datetime.now(timezone.utc) + timedelta(minutes=int(ACCESS_TOKEN_EXPIRE_MINUTES))
    
    to_encode.update({"exp": expire})
    encoded_jwt = jwt.encode(to_encode, SECRET_KEY, algorithm=ALGORITHM)
    return encoded_jwt