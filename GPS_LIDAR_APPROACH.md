# GPS Coordinate Estimation for Detected Signs

## Mathematical Approach

### Overview
To estimate the GPS coordinates of a detected sign, we need to:
1. Get the 3D position of the sign relative to the device
2. Transform this to world coordinates using device orientation
3. Add the offset to the device's GPS location

### Coordinate Systems

1. **Image Space (2D)**: Pixel coordinates `(u, v)` in the camera image
2. **Camera Space (3D)**: Right-handed coordinate system with:
   - X: right
   - Y: down
   - Z: forward (into the scene)
3. **Device Space (3D)**: Device orientation relative to world
4. **World Space (3D)**: Earth-centered coordinates
5. **GPS Coordinates**: Latitude, Longitude, Altitude

### Step-by-Step Calculation

#### Step 1: Get Bounding Box Center
From YOLO detection, we have normalized bounding box `[x1, y1, x2, y2]` (0-1 range).

```python
# Convert to pixel coordinates
img_width, img_height = frame.shape[1], frame.shape[0]
center_x = (x1 + x2) / 2 * img_width
center_y = (y1 + y2) / 2 * img_height
```

#### Step 2: Get Depth from LiDAR
Query the LiDAR depth map at the center pixel:
```python
depth = lidar_depth_map[int(center_y), int(center_x)]  # in meters
```

#### Step 3: Camera Intrinsics
We need camera calibration parameters:
- `fx, fy`: Focal length in pixels
- `cx, cy`: Principal point (image center)
- These can be obtained from ARKit or camera calibration

#### Step 4: Convert Pixel to Camera Ray
Convert 2D pixel to 3D ray direction in camera space:
```python
# Normalize pixel coordinates
x_norm = (center_x - cx) / fx
y_norm = (center_y - cy) / fy

# Ray direction (normalized)
ray_direction = np.array([x_norm, y_norm, 1.0])
ray_direction = ray_direction / np.linalg.norm(ray_direction)
```

#### Step 5: Scale by Depth to Get 3D Point
```python
# 3D point in camera space
point_camera = ray_direction * depth
```

#### Step 6: Transform to World Coordinates
Use device orientation (heading, pitch, roll) to transform:
```python
# Rotation matrix from device orientation
R = rotation_matrix_from_euler(heading, pitch, roll)

# Transform to world space (relative to device)
point_world = R @ point_camera
```

#### Step 7: Convert to GPS Coordinates
Add the offset to device GPS location:
```python
# Device GPS location
device_lat, device_lon, device_alt = get_device_gps()

# Convert world offset to GPS offset
# Using Haversine formula for small distances
sign_lat, sign_lon = offset_gps(device_lat, device_lon, point_world[0], point_world[1])
sign_alt = device_alt + point_world[2]
```

### GPS Offset Calculation

For small distances (< 1km), we can use simple approximation:
```python
import math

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
    lon_rad = math.radians(lon)
    
    # Calculate offsets
    dlat = offset_north_m / R
    dlon = offset_east_m / (R * math.cos(lat_rad))
    
    # New coordinates
    new_lat = lat + math.degrees(dlat)
    new_lon = lon + math.degrees(dlon)
    
    return new_lat, new_lon
```

### Calibration Requirements

**YES, calibration is needed:**

1. **Camera Intrinsics**:
   - Focal length (`fx`, `fy`)
   - Principal point (`cx`, `cy`)
   - Can be obtained from ARKit or camera calibration

2. **Camera-LiDAR Alignment**:
   - LiDAR and camera may have different coordinate systems
   - Need transformation matrix between them
   - ARKit provides this automatically

3. **Device Orientation**:
   - Heading (azimuth): 0-360° (0 = North)
   - Pitch: -90° to +90° (positive = up)
   - Roll: -180° to +180° (positive = right tilt)
   - Use CoreMotion framework

4. **GPS Accuracy**:
   - Device GPS accuracy varies (typically 5-10m)
   - Consider using GPS + compass for better heading

### Implementation Notes

1. **ARKit Integration**:
   - ARKit provides synchronized camera + LiDAR data
   - Automatic camera intrinsics
   - World tracking with device pose

2. **Coordinate System Alignment**:
   - ARKit uses different coordinate system than camera
   - Need to transform between ARKit world space and camera space

3. **Error Sources**:
   - GPS accuracy: ±5-10m
   - LiDAR depth accuracy: ±2-5cm (at close range)
   - Orientation accuracy: ±1-2°
   - Combined error: ~10-15m at 50m distance

4. **Best Practices**:
   - Use ARKit for automatic calibration
   - Filter GPS readings (remove outliers)
   - Average multiple depth samples around bounding box center
   - Consider sign height (not just center point)

### Alternative: Using ARKit World Tracking

If using ARKit, we can directly get world coordinates:
```swift
// ARKit provides:
// - Camera intrinsics
// - LiDAR depth
// - World transform matrix
// - Device pose

// Transform detection point to world space
let worldPoint = arView.session.currentFrame?.camera.transform * cameraPoint
```

This is simpler but requires full ARKit integration.
