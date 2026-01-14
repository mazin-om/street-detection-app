"""
Coordinate calculation module for estimating GPS coordinates of detected signs.
Uses camera intrinsics, LiDAR depth, device orientation, and GPS location.
"""

import numpy as np
import math
import logging

logger = logging.getLogger(__name__)


def offset_gps(lat, lon, offset_north_m, offset_east_m):
    """
    Calculate GPS coordinates from offset in meters.
    
    Args:
        lat, lon: Starting GPS coordinates (degrees)
        offset_north_m: North offset in meters (positive = north)
        offset_east_m: East offset in meters (positive = east)
    
    Returns:
        (new_lat, new_lon) in degrees
    """
    # Earth radius in meters
    R = 6371000
    
    # Convert to radians
    lat_rad = math.radians(lat)
    
    # Validate latitude to avoid division by zero at poles
    if abs(lat) >= 90.0:
        raise ValueError(f"Invalid latitude: {lat} (must be between -90 and 90 degrees)")
    
    # Calculate latitude offset (constant regardless of latitude)
    # 1 degree of latitude ≈ 111km everywhere
    dlat = offset_north_m / R
    
    # Calculate longitude offset (varies with latitude)
    # At equator: cos(0) = 1, normal conversion
    # At higher latitudes: cos(lat) < 1, so same meter offset = larger degree change
    # This accounts for longitude lines converging toward poles
    cos_lat = math.cos(lat_rad)
    if abs(cos_lat) < 1e-10:  # Near poles, avoid division by zero
        raise ValueError(f"Latitude too close to pole: {lat} (longitude calculation invalid)")
    
    dlon = offset_east_m / (R * cos_lat)
    
    # New coordinates
    new_lat = lat + math.degrees(dlat)
    new_lon = lon + math.degrees(dlon)
    
    # Validate output coordinates
    if not (-90 <= new_lat <= 90) or not (-180 <= new_lon <= 180):
        raise ValueError(f"Calculated coordinates out of range: ({new_lat}, {new_lon})")
    
    return new_lat, new_lon


def euler_to_rotation_matrix(heading, pitch, roll):
    """
    Convert Euler angles (heading, pitch, roll) to rotation matrix.
    
    Args:
        heading: Heading in degrees (0 = North, positive = clockwise)
        pitch: Pitch in degrees (positive = up)
        roll: Roll in degrees (positive = right tilt)
    
    Returns:
        3x3 rotation matrix
    """
    # Convert to radians
    h = math.radians(heading)
    p = math.radians(pitch)
    r = math.radians(roll)
    
    # Rotation matrices
    # Heading (rotation around Z axis)
    R_z = np.array([
        [math.cos(h), -math.sin(h), 0],
        [math.sin(h), math.cos(h), 0],
        [0, 0, 1]
    ])
    
    # Pitch (rotation around Y axis)
    R_y = np.array([
        [math.cos(p), 0, math.sin(p)],
        [0, 1, 0],
        [-math.sin(p), 0, math.cos(p)]
    ])
    
    # Roll (rotation around X axis)
    R_x = np.array([
        [1, 0, 0],
        [0, math.cos(r), -math.sin(r)],
        [0, math.sin(r), math.cos(r)]
    ])
    
    # Combined rotation: R = R_z * R_y * R_x
    R = R_z @ R_y @ R_x
    
    return R


def pixel_to_camera_ray(pixel_x, pixel_y, fx, fy, cx, cy):
    """
    Convert pixel coordinates to normalized camera ray direction.
    
    Args:
        pixel_x, pixel_y: Pixel coordinates
        fx, fy: Focal length in pixels
        cx, cy: Principal point in pixels
    
    Returns:
        Normalized 3D ray direction vector [x, y, z]
    """
    # Normalize pixel coordinates
    x_norm = (pixel_x - cx) / fx
    y_norm = (pixel_y - cy) / fy
    
    # Ray direction (normalized)
    ray_direction = np.array([x_norm, y_norm, 1.0])
    ray_direction = ray_direction / np.linalg.norm(ray_direction)
    
    return ray_direction


def calculate_sign_gps(
    bbox_normalized,
    image_width,
    image_height,
    camera_calibration,
    device_gps,
    device_orientation,
    depth=None,
    default_depth=50.0
):
    """
    Calculate GPS coordinates of a detected sign.
    
    Args:
        bbox_normalized: Normalized bounding box [x1, y1, x2, y2] (0-1)
        image_width, image_height: Image dimensions in pixels
        camera_calibration: Dict with fx, fy, cx, cy
        device_gps: Dict with latitude, longitude, altitude
        device_orientation: Dict with heading, pitch, roll (degrees)
        depth: LiDAR depth in meters (optional)
        default_depth: Default depth if LiDAR not available (meters)
    
    Returns:
        Dict with gps_latitude, gps_longitude, gps_altitude, depth
    """
    try:
        # Extract bounding box center
        x1, y1, x2, y2 = bbox_normalized
        center_x = (x1 + x2) / 2.0 * image_width
        center_y = (y1 + y2) / 2.0 * image_height
        
        # Use provided depth or default
        if depth is None or depth <= 0:
            depth = default_depth
            logger.debug(f"Using default depth: {default_depth}m")
        
        # Get camera intrinsics
        fx = camera_calibration.get('fx', image_width)
        fy = camera_calibration.get('fy', image_width)  # Assume square pixels
        cx = camera_calibration.get('cx', image_width / 2.0)
        cy = camera_calibration.get('cy', image_height / 2.0)
        
        # Convert pixel to camera ray
        ray_direction = pixel_to_camera_ray(center_x, center_y, fx, fy, cx, cy)
        
        # Scale by depth to get 3D point in camera space
        point_camera = ray_direction * depth
        
        # Get device orientation
        heading = device_orientation.get('heading', 0.0)
        pitch = device_orientation.get('pitch', 0.0)
        roll = device_orientation.get('roll', 0.0)
        
        # Create rotation matrix
        R = euler_to_rotation_matrix(heading, pitch, roll)
        
        # Transform to world space (relative to device)
        point_world = R @ point_camera
        
        # Get device GPS
        device_lat = device_gps.get('latitude')
        device_lon = device_gps.get('longitude')
        device_alt = device_gps.get('altitude', 0.0)
        
        # Convert world offset to GPS offset
        # point_world: [x, y, z] where:
        #   x: right (east)
        #   y: down (south)
        #   z: forward (north)
        offset_east = point_world[0]  # X -> East
        offset_north = -point_world[2]  # -Z -> North (camera looks forward, which is north)
        offset_up = -point_world[1]  # -Y -> Up
        
        # Calculate sign GPS coordinates
        sign_lat, sign_lon = offset_gps(device_lat, device_lon, offset_north, offset_east)
        sign_alt = device_alt + offset_up
        
        return {
            'gps_latitude': sign_lat,
            'gps_longitude': sign_lon,
            'gps_altitude': sign_alt,
            'depth': depth,
        }
        
    except Exception as e:
        logger.error(f"Error calculating sign GPS: {str(e)}")
        import traceback
        logger.error(traceback.format_exc())
        return None
