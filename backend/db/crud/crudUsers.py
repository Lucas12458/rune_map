from db.core.database import SessionLocal
from db.models.users import User
from sqlalchemy import select, or_
from sqlalchemy.exc import IntegrityError


def add_user(
    username: str,
    email: str,
    password_hash: str,
    xp: int = 0,
    level: int = 1,
) -> User:
    """Crée un utilisateur avec son mot de passe haché et ses stats initiales."""
    user = User(
        username=username,
        email=email.lower(),
        password_hash=password_hash,
        xp=xp,
        level=level,
    )
    with SessionLocal() as session:
        session.add(user)
        session.commit()
        session.refresh(user)
        # Force le chargement des attributs avant fermeture de la session
        _ = (user.id, user.username, user.email, user.xp, user.level)
        return user


def select_user(id: int) -> User | None:
    """Récupère un utilisateur par son identifiant unique."""
    with SessionLocal() as session:
        user = session.get(User, id)
        if user is not None:
            _ = (user.id, user.username, user.email, user.xp, user.level)
        return user


def select_user_by_email(email: str) -> User | None:
    """Trouve un utilisateur via son adresse email (insensible à la casse)."""
    with SessionLocal() as session:
        stmt = select(User).where(User.email == email.lower())
        user = session.scalars(stmt).first()
        if user is not None:
            _ = (user.id, user.username, user.email, user.password_hash, user.xp, user.level)
        return user


def select_user_by_email_or_username(email: str, username: str) -> User | None:
    """Vérifie l'existence d'un compte partageant soit le même email, soit le même pseudo."""
    with SessionLocal() as session:
        stmt = select(User).where(
            or_(
                User.email == email.lower(),
                User.username == username,
            )
        )
        user = session.scalars(stmt).first()
        if user is not None:
            _ = (user.id, user.username, user.email, user.xp, user.level)
        return user


def update_user(id: int, **fields) -> User | None:
    """Met à jour partiellement les attributs autorisés d'un profil."""
    allowed_fields = {"username", "email", "xp", "level"}

    with SessionLocal() as session:
        user = session.get(User, id)
        if user is None:
            return None

        for key, value in fields.items():
            if key in allowed_fields and value is not None:
                if key == "email" and isinstance(value, str):
                    value = value.lower()
                setattr(user, key, value)

        try:
            session.commit()
            session.refresh(user)
            _ = (user.id, user.username, user.email, user.xp, user.level)
            return user
        except IntegrityError:
            session.rollback()
            raise


def delete_user(id: int) -> bool:
    """Supprime un utilisateur. Retourne True si l'opération a réussi, False si l'utilisateur n'existait pas."""
    with SessionLocal() as session:
        user = session.get(User, id)
        if user is None:
            return False
        session.delete(user)
        session.commit()
        return True