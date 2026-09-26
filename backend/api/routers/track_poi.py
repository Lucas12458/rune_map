from pydantic import BaseModel, ConfigDict, Field
from fastapi import APIRouter, HTTPException, Query, Response, status

from db.crud.crudTrackPOI import (
    add_poi_to_track,
    get_pois_by_track_id,
    get_track_poi,
    get_tracks_by_poi_id,
    remove_poi_from_track,
    update_poi_step_order,
)


class TrackPoiBase(BaseModel):
    """Base attributes for track-POI association."""

    step_order: int = Field(
        default=0, ge=0, description="Sequential index of the POI along the track."
    )


class TrackPoiCreate(TrackPoiBase):
    """Payload to link a POI to a track."""

    track_id: int
    poi_id: int


class TrackPoiUpdate(TrackPoiBase):
    """Payload to update the step order of a linked POI."""

    pass


class TrackPoiResponse(TrackPoiBase):
    """Schema representing the track-POI link."""

    track_id: int
    poi_id: int

    model_config = ConfigDict(from_attributes=True)




router = APIRouter(prefix="/track-pois", tags=["Track POI Associations"])


@router.post(
    "",
    response_model=TrackPoiResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Associate a POI with a track",
)
def link_poi_to_track(payload: TrackPoiCreate):
    """Link a Point of Interest to a Track at a given step order."""
    existing = get_track_poi(track_id=payload.track_id, poi_id=payload.poi_id)
    if existing:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="This POI is already associated with this track.",
        )

    return add_poi_to_track(
        track_id=payload.track_id,
        poi_id=payload.poi_id,
        step_order=payload.step_order,
    )


@router.get(
    "/track/{track_id}",
    response_model=list[TrackPoiResponse],
    status_code=status.HTTP_200_OK,
    summary="Get all POIs for a track",
)
def list_pois_for_track(track_id: int):
    """Retrieve all POIs associated with a track ordered by step order."""
    return get_pois_by_track_id(track_id=track_id)


@router.get(
    "/poi/{poi_id}",
    response_model=list[TrackPoiResponse],
    status_code=status.HTTP_200_OK,
    summary="Get all tracks containing a POI",
)
def list_tracks_for_poi(poi_id: int):
    """Retrieve all tracks that include a given POI."""
    return get_tracks_by_poi_id(poi_id=poi_id)


@router.get(
    "/single",
    response_model=TrackPoiResponse,
    status_code=status.HTTP_200_OK,
    summary="Get single track-POI link",
)
def retrieve_track_poi_link(
    track_id: int = Query(..., description="Track ID"),
    poi_id: int = Query(..., description="POI ID"),
):
    """Retrieve an association by its composite key."""
    link = get_track_poi(track_id=track_id, poi_id=poi_id)
    if link is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Track-POI association not found.",
        )
    return link


@router.put(
    "",
    response_model=TrackPoiResponse,
    status_code=status.HTTP_200_OK,
    summary="Update step order of a linked POI",
)
def edit_poi_order(
    payload: TrackPoiUpdate,
    track_id: int = Query(..., description="Track ID"),
    poi_id: int = Query(..., description="POI ID"),
    
):
    """Update the step order of a POI inside a track."""
    updated = update_poi_step_order(
        track_id=track_id,
        poi_id=poi_id,
        step_order=payload.step_order,
    )
    if updated is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Track-POI association not found.",
        )
    return updated


@router.delete(
    "",
    status_code=status.HTTP_204_NO_CONTENT,
    summary="Remove a POI from a track",
)
def unlink_poi_from_track(
    track_id: int = Query(..., description="Track ID"),
    poi_id: int = Query(..., description="POI ID"),
):
    """Delete a track-POI association."""
    success = remove_poi_from_track(track_id=track_id, poi_id=poi_id)
    if not success:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Track-POI association not found.",
        )
    return Response(status_code=status.HTTP_204_NO_CONTENT)