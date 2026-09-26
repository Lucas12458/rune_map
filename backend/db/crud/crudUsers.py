from db.core.database import SessionLocal
from db.models.users import User
from sqlalchemy import select




def add_user(username: str,xp : int|None,level : int |None) -> User:
    user = User(username = username,xp = xp, level = level)
    with SessionLocal() as session:
        session.add(user)
        session.commit()
        session.refresh(user)
        return user
       

def select_user(id:int):
    with SessionLocal() as session:
        user = session.get(User, id)
        return user

def update_user(
    id: int,
    username: str | None = None,
    xp: int | None = None,
    level: int | None = None,
) -> User | None:
    with SessionLocal() as session:
        user = session.get(User, id)
        if user is None:
            return None

        if username is not None:
            user.username = username
        if xp is not None:
            user.xp = xp
        if level is not None:
            user.level = level

        session.commit()
        session.refresh(user)
        return user


def delete_user(id:int) -> None:
        with SessionLocal() as session:
            user = session.get(User, id)
            if user is None:
                return None
            session.delete(user)
            session.commit()