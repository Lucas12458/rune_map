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
    """Create a user with hashed password and initial stats.

    Args:
        username: Desired username.
        email: User email address.
        password_hash: Securely hashed password.
        xp: Initial experience points (defaults to 0).
        level: Initial user level (defaults to 1).

    Returns:
        The newly created User instance.
    """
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
        # Eagerly load attributes before closing the session
        _ = (user.id, user.username, user.email, user.xp, user.level)
        return user


def select_user(id: int) -> User | None:
    """Retrieve a user by their unique identifier.

    Args:
        id: Unique user identifier.

    Returns:
        The User instance if found, None otherwise.
    """
    with SessionLocal() as session:
        user = session.get(User, id)
        if user is not None:
            _ = (user.id, user.username, user.email, user.xp, user.level)
        return user


def select_user_by_email(email: str) -> User | None:
    """Find a user by email address (case-insensitive).

    Args:
        email: Email address to search for.

    Returns:
        The User instance if found, None otherwise.
    """
    with SessionLocal() as session:
        stmt = select(User).where(User.email == email.lower())
        user = session.scalars(stmt).first()
        if user is not None:
            _ = (user.id, user.username, user.email, user.password_hash, user.xp, user.level)
        return user


def select_user_by_email_or_username(email: str, username: str) -> User | None:
    """Check for an existing account sharing either the same email or username.

    Args:
        email: Email address to check.
        username: Username to check.

    Returns:
        The User instance if found, None otherwise.
    """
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
    """Partially update allowed attributes of a user profile.

    Args:
        id: Identifier of the user to update.
        **fields: Keyword arguments of fields to update ('username', 'email', 'xp', 'level').

    Returns:
        The updated User instance, or None if the user does not exist.
    """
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
    """Delete a user by identifier.

    Args:
        id: Identifier of the user to delete.

    Returns:
        True if the operation succeeded, False if the user was not found.
    """
    with SessionLocal() as session:
        user = session.get(User, id)
        if user is None:
            return False
        session.delete(user)
        session.commit()
        return True
