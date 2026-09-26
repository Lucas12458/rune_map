from typing import Any
from geoalchemy2.elements import WKBElement
from geoalchemy2.shape import to_shape
from pydantic import BaseModel, ConfigDict, field_validator
from shapely.geometry import Point
from api.utils.geometry_utils import linestring_to_wkt,point_to_wkt
from fastapi import APIRouter, HTTPException, Query, Response, status

from db.crud.crudPOI import (
    add_poi,
    delete_poi,
    get_all_pois,
    get_nearby_pois,
    get_poi_by_id,
    update_poi,
)


class PointOfInterestBase(BaseModel):
    """Common fields for a point of interest."""

    name: str
    type: str
    description: str | None = None


class PointOfInterestCreate(PointOfInterestBase):
    """Payload to create a new point of interest."""

    position: list[float]  # [longitude, latitude]

    @field_validator("position")
    @classmethod
    def validate_coordinates(cls, v: list[float]) -> list[float]:
        if len(v) != 2:
            raise ValueError("Coordinates must be [longitude, latitude].")
        lon, lat = v
        if not (-180.0 <= lon <= 180.0):
            raise ValueError("Longitude must be between -180.0 and 180.0.")
        if not (-90.0 <= lat <= 90.0):
            raise ValueError("Latitude must be between -90.0 and 90.0.")
        return v


class PointOfInterestUpdate(BaseModel):
    """Payload to partially update a point of interest."""

    name: str | None = None
    type: str | None = None
    description: str | None = None
    position: list[float] | None = None

    @field_validator("position")
    @classmethod
    def validate_optional_coordinates(
        cls, v: list[float] | None
    ) -> list[float] | None:
        if v is None:
            return None
        if len(v) != 2:
            raise ValueError("Coordinates must be [longitude, latitude].")
        lon, lat = v
        if not (-180.0 <= lon <= 180.0):
            raise ValueError("Longitude must be between -180.0 and 180.0.")
        if not (-90.0 <= lat <= 90.0):
            raise ValueError("Latitude must be between -90.0 and 90.0.")
        return v


class PointOfInterestResponse(PointOfInterestBase):
    """Public POI response containing GeoJSON coordinates."""

    id: int
    position: list[float]  # [longitude, latitude]

    model_config = ConfigDict(from_attributes=True)

    @field_validator("position", mode="before")
    @classmethod
    def convert_wkb_point_to_geojson(cls, v: Any) -> list[float]:
        if isinstance(v, WKBElement):
            geom = to_shape(v)
            if isinstance(geom, Point):
                return [float(geom.x), float(geom.y)]
            raise ValueError("Spatial data is not a valid Point geometry.")
        return v






router = APIRouter(prefix="/pois", tags=["Points of Interest"])


@router.get(
    "/nearby",
    response_model=list[PointOfInterestResponse],
    status_code=status.HTTP_200_OK,
    summary="Find nearby POIs",
)
def find_nearby_pois(
    longitude: float = Query(
        ..., ge=-180.0, le=180.0, description="Player longitude in WGS 84"
    ),
    latitude: float = Query(
        ..., ge=-90.0, le=90.0, description="Player latitude in WGS 84"
    ),
    radius_meters: float = Query(
        500.0,
        gt=0.0,
        le=50000.0,
        description="Search distance in meters (default 500m)",
    ),
):
    """Retrieve all POIs within a given radius using PostGIS ST_DWithin."""
    return get_nearby_pois(
        longitude=longitude,
        latitude=latitude,
        radius_meters=radius_meters,
    )


@router.get(
    "",
    response_model=list[PointOfInterestResponse],
    status_code=status.HTTP_200_OK,
    summary="List all POIs",
)
def list_pois(
    skip: int = Query(0, ge=0),
    limit: int = Query(100, ge=1, le=500),
):
    """Retrieve a paginated list of all points of interest."""
    return get_all_pois(skip=skip, limit=limit)


@router.get(
    "/{poi_id}",
    response_model=PointOfInterestResponse,
    status_code=status.HTTP_200_OK,
    summary="Get POI by ID",
)
def retrieve_poi(poi_id: int):
    """Retrieve a single POI by its primary key."""
    poi = get_poi_by_id(poi_id)
    if poi is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"POI with ID {poi_id} not found.",
        )
    return poi


@router.post(
    "",
    response_model=PointOfInterestResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Create a new POI",
)
def create_poi(poi_data: PointOfInterestCreate):
    """Register a new POI at a specific geographic coordinate."""
    position_wkt = point_to_wkt(poi_data.position)

    poi = add_poi(
        name=poi_data.name,
        type=poi_data.type,
        position=position_wkt,
        description=poi_data.description,
    )
    return poi


@router.put(
    "/{poi_id}",
    response_model=PointOfInterestResponse,
    status_code=status.HTTP_200_OK,
    summary="Update a POI",
)
def edit_poi(poi_id: int, poi_data: PointOfInterestUpdate):
    """Update POI metadata and spatial position."""
    position_wkt = (
        point_to_wkt(poi_data.position)
        if poi_data.position is not None
        else None
    )

    updated = update_poi(
        poi_id=poi_id,
        name=poi_data.name,
        type=poi_data.type,
        position=position_wkt,
        description=poi_data.description,
    )
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"POI with ID {poi_id} not found.",
        )
    return updated


@router.delete(
    "/{poi_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Delete a POI",
)
def remove_poi(poi_id: int):
    """Delete a point of interest."""
    success = delete_poi(poi_id)
    if not success:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"POI with ID {poi_id} not found.",
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)