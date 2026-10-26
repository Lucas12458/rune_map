from typing import Any
from geoalchemy2.elements import WKBElement
from geoalchemy2.shape import to_shape
from shapely.geometry import Point
from api.utils.geometry_utils import linestring_to_wkt,point_to_wkt
from pydantic import BaseModel, ConfigDict, field_validator
from fastapi import APIRouter, HTTPException, Response, status

from db.crud.crudTracks import (
    add_track,
    delete_track,
    get_all_tracks,
    get_track_by_id,
    update_track,
)


# ============================================================================
# SCHEMAS
# ============================================================================

class TrackCreate(BaseModel):
    """Payload to create a new track."""

    title: str
    description: str | None = None
    reward_xp: int = 100
    start_point: list[float]  # [longitude, latitude]
    end_point: list[float]  # [longitude, latitude]
    route_geometry: list[list[float]] | None = None  # [[lon, lat], ...]
    distance_meters: float | None = None
    estimated_duration_minutes: int | None = None

    @field_validator("start_point", "end_point")
    @classmethod
    def validate_point_coordinates(cls, v: list[float]) -> list[float]:
        if len(v) != 2:
            raise ValueError("Coordinates must be [longitude, latitude].")
        lon, lat = v
        if not (-180.0 <= lon <= 180.0):
            raise ValueError("Longitude must be between -180 and 180.")
        if not (-90.0 <= lat <= 90.0):
            raise ValueError("Latitude must be between -90 and 90.")
        return v

    @field_validator("route_geometry")
    @classmethod
    def validate_route_geometry(
        cls, v: list[list[float]] | None
    ) -> list[list[float]] | None:
        if v is None:
            return None
        if len(v) < 2:
            raise ValueError("LineString must contain at least 2 points.")
        for coord in v:
            if len(coord) != 2:
                raise ValueError("Each coordinate must be [longitude, latitude].")
        return v


class TrackUpdate(BaseModel):
    """Payload to partially update an existing track."""

    title: str | None = None
    description: str | None = None
    reward_xp: int | None = None
    start_point: list[float] | None = None
    end_point: list[float] | None = None
    route_geometry: list[list[float]] | None = None
    distance_meters: float | None = None
    estimated_duration_minutes: int | None = None


class TrackResponse(BaseModel):
    """API response schema containing GeoJSON-formatted coordinates."""

    id: int
    title: str
    description: str | None
    reward_xp: int
    start_point: list[float]  # [longitude, latitude]
    end_point: list[float]  # [longitude, latitude]
    route_geometry: list[list[float]] | None  # [[lon, lat], ...]
    distance_meters: float | None
    estimated_duration_minutes: int | None

    model_config = ConfigDict(from_attributes=True)

    @field_validator("start_point", "end_point", mode="before")
    @classmethod
    def convert_wkb_point_to_geojson(cls, v: Any) -> list[float]:
        if isinstance(v, WKBElement):
            point = to_shape(v)
            if isinstance(point, Point):
                return [float(point.x), float(point.y)]
            raise ValueError("Spatial element is not a valid Point geometry.")
        return v

    @field_validator("route_geometry", mode="before")
    @classmethod
    def convert_wkb_linestring_to_geojson(
        cls, v: Any
    ) -> list[list[float]] | None:
        if v is None:
            return None
        if isinstance(v, WKBElement):
            line = to_shape(v)
            return [[float(x), float(y)] for x, y in line.coords]
        return v


router = APIRouter(tags=["Tracks"])


@router.get("/tracks",
    response_model=list[TrackResponse],
    status_code=status.HTTP_200_OK,
    summary="Get all tracks",
)
def list_tracks(skip: int = 0, limit: int = 100):
    """Retrieve a paginated list of tracks."""
    return get_all_tracks(skip=skip, limit=limit)


@router.get("/tracks/{track_id}",
    response_model=TrackResponse,
    status_code=status.HTTP_200_OK,
    summary="Get track by ID",
)
def retrieve_track(track_id: int):
    """Retrieve details and geometry of a single track."""
    track = get_track_by_id(track_id)
    if track is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Track with ID {track_id} not found.",
        )
    return track


@router.post("/tracks",
    response_model=TrackResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a new track",
)
def create_track(track_data: TrackCreate):
    """Create a new track with start, end, and optional path geometry."""
    start_wkt = point_to_wkt(track_data.start_point)
    end_wkt = point_to_wkt(track_data.end_point)
    route_wkt = (
        linestring_to_wkt(track_data.route_geometry)
        if track_data.route_geometry
        else None
    )

    track = add_track(
        title=track_data.title,
        description=track_data.description,
        reward_xp=track_data.reward_xp,
        start_wkt=start_wkt,
        end_wkt=end_wkt,
        route_wkt=route_wkt,
        distance_meters=track_data.distance_meters,
        duration=track_data.estimated_duration_minutes,
    )
    return track


@router.put("/tracks/{track_id}",
    response_model=TrackResponse,
    status_code=status.HTTP_200_OK,
    summary="Update an existing track",
)
def edit_track(track_id: int, track_data: TrackUpdate):
    """Update fields and coordinates of an existing track."""
    start_wkt = (
        point_to_wkt(track_data.start_point)
        if track_data.start_point is not None
        else None
    )
    end_wkt = (
        point_to_wkt(track_data.end_point)
        if track_data.end_point is not None
        else None
    )
    route_wkt = (
        linestring_to_wkt(track_data.route_geometry)
        if track_data.route_geometry is not None
        else None
    )

    updated = update_track(
        track_id=track_id,
        title=track_data.title,
        description=track_data.description,
        reward_xp=track_data.reward_xp,
        start_wkt=start_wkt,
        end_wkt=end_wkt,
        route_wkt=route_wkt,
        distance_meters=track_data.distance_meters,
        duration=track_data.estimated_duration_minutes,
    )
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Track with ID {track_id} not found.",
        )
    return updated


@router.delete("/tracks/{track_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a track",
)
def remove_track(track_id: int):
    """Delete a track and its related records."""
    success = delete_track(track_id)
    if not success:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Track with ID {track_id} not found.",
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)