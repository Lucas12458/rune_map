from datetime import datetime, timezone
from sqlalchemy import select, func
from db.core.database import SessionLocal
from db.models.userPoiInteractions import UserPoiInteraction


# ============================================================================
# CREATE / RECORD INTERACTION (UPSERT LOGIC)
# ============================================================================

def record_poi_interaction(user_id: int, poi_id: int) -> UserPoiInteraction:
    """Record an interaction between a user and a POI.

    If the user has never interacted with this POI, creates a new entry with count=1.
    If an entry already exists, increments the count and updates last_interacted_at to now.

    Args:
        user_id: Identifier of the user.
        poi_id: Identifier of the POI.

    Returns:
        The created or updated UserPoiInteraction instance.
    """
    with SessionLocal() as session:
        stmt = select(UserPoiInteraction).where(
            UserPoiInteraction.user_id == user_id,
            UserPoiInteraction.poi_id == poi_id,
        )
        interaction = session.scalars(stmt).first()

        if interaction is None:
            interaction = UserPoiInteraction(
                user_id=user_id,
                poi_id=poi_id,
                interaction_count=1,
            )
            session.add(interaction)
        else:
            interaction.interaction_count += 1
            interaction.last_interacted_at = datetime.now(timezone.utc)

        session.commit()
        session.refresh(interaction)
        return interaction


# ============================================================================
# READ
# ============================================================================

def get_user_poi_interaction(
    user_id: int, poi_id: int
) -> UserPoiInteraction | None:
    """Retrieve interaction record for a specific user and POI pair.

    Args:
        user_id: Identifier of the user.
        poi_id: Identifier of the POI.

    Returns:
        The UserPoiInteraction instance if found, None otherwise.
    """
    with SessionLocal() as session:
        stmt = select(UserPoiInteraction).where(
            UserPoiInteraction.user_id == user_id,
            UserPoiInteraction.poi_id == poi_id,
        )
        return session.scalars(stmt).first()


def get_interactions_by_user(
    user_id: int, skip: int = 0, limit: int = 100
) -> list[UserPoiInteraction]:
    """Retrieve all POI interactions performed by a specific user.

    Args:
        user_id: Identifier of the user.
        skip: Number of records to skip.
        limit: Maximum number of records to return.

    Returns:
        A list of UserPoiInteraction instances.
    """
    with SessionLocal() as session:
        stmt = (
            select(UserPoiInteraction)
            .where(UserPoiInteraction.user_id == user_id)
            .order_by(UserPoiInteraction.last_interacted_at.desc())
            .offset(skip)
            .limit(limit)
        )
        return list(session.scalars(stmt).all())


def is_poi_ready_for_user(
    user_id: int, poi_id: int, cooldown_seconds: int = 300
) -> bool:
    """Check if a POI is off cooldown and ready to be spun/interacted with.

    Args:
        user_id: Identifier of the user.
        poi_id: Identifier of the POI.
        cooldown_seconds: Cooldown duration in seconds (defaults to 300s / 5 min).

    Returns:
        True if the POI can be interacted with, False if still on cooldown.
    """
    interaction = get_user_poi_interaction(user_id=user_id, poi_id=poi_id)
    if interaction is None:
        return True

    now = datetime.now(timezone.utc)
    last_interaction = interaction.last_interacted_at

    # Ensure timezone alignment for naive/aware datetimes
    if last_interaction.tzinfo is None:
        last_interaction = last_interaction.replace(tzinfo=timezone.utc)

    elapsed_seconds = (now - last_interaction).total_seconds()
    return elapsed_seconds >= cooldown_seconds


# ============================================================================
# UPDATE
# ============================================================================

def reset_poi_interaction(
    user_id: int, poi_id: int
) -> UserPoiInteraction | None:
    """Reset the interaction counter and timestamp for a user and POI.

    Args:
        user_id: Identifier of the user.
        poi_id: Identifier of the POI.

    Returns:
        The updated UserPoiInteraction instance, or None if not found.
    """
    with SessionLocal() as session:
        stmt = select(UserPoiInteraction).where(
            UserPoiInteraction.user_id == user_id,
            UserPoiInteraction.poi_id == poi_id,
        )
        interaction = session.scalars(stmt).first()
        if interaction is None:
            return None

        interaction.interaction_count = 0
        interaction.last_interacted_at = datetime.now(timezone.utc)

        session.commit()
        session.refresh(interaction)
        return interaction


# ============================================================================
# DELETE
# ============================================================================

def delete_user_poi_interaction(user_id: int, poi_id: int) -> bool:
    """Delete a user-POI interaction record.

    Args:
        user_id: Identifier of the user.
        poi_id: Identifier of the POI.

    Returns:
        True if the record was deleted, False if it was not found.
    """
    with SessionLocal() as session:
        stmt = select(UserPoiInteraction).where(
            UserPoiInteraction.user_id == user_id,
            UserPoiInteraction.poi_id == poi_id,
        )
        interaction = session.scalars(stmt).first()
        if interaction is None:
            return False

        session.delete(interaction)
        session.commit()
        return True