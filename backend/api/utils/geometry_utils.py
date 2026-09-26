def point_to_wkt(coordinates: list[float]) -> str:
    """Convert [longitude, latitude] to WKT string."""
    return f"POINT({coordinates[0]} {coordinates[1]})"


def linestring_to_wkt(coordinates: list[list[float]]) -> str:
    """Convert [[lon, lat], ...] coordinates to WKT LineString."""
    points_str = ", ".join(f"{coord[0]} {coord[1]}" for coord in coordinates)
    return f"LINESTRING({points_str})"