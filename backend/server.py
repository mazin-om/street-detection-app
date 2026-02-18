"""
Backend server for street sign detection with CUDA GPU processing.
Receives video frames from the Flutter app and processes them with GPU.
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
import cv2
import numpy as np
from datetime import datetime
import logging
from werkzeug.utils import secure_filename
import math
from coordinate_calculator import offset_gps

# Try to import torch for GPU support (optional)
try:
    import torch
    TORCH_AVAILABLE = True
    CUDA_AVAILABLE = torch.cuda.is_available()
    DEVICE = torch.device('cuda' if CUDA_AVAILABLE else 'cpu')
except ImportError:
    TORCH_AVAILABLE = False
    CUDA_AVAILABLE = False
    DEVICE = None

# Configure logging early
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Try to import ultralytics for YOLO support
try:
    from ultralytics import YOLO
    YOLO_AVAILABLE = True
except ImportError:
    YOLO_AVAILABLE = False
    # Logger will be available after this point

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter app

# YOLO Model - loaded at startup
yolo_model = None
MODEL_PATH = 'models/yolov8s_best.pt'  # Relative to backend directory

# Log GPU status
if TORCH_AVAILABLE:
    logger.info(f"PyTorch Available: {TORCH_AVAILABLE}")
    logger.info(f"CUDA Available: {CUDA_AVAILABLE}")
    if CUDA_AVAILABLE:
        logger.info(f"CUDA Device: {torch.cuda.get_device_name(0)}")
        logger.info(f"CUDA Version: {torch.version.cuda}")
else:
    logger.info("PyTorch not installed - GPU processing disabled (CPU only)")
    CUDA_AVAILABLE = False

# Load YOLO model
if YOLO_AVAILABLE:
    try:
        import os
        model_full_path = os.path.join(os.path.dirname(__file__), MODEL_PATH)
        if os.path.exists(model_full_path):
            logger.info(f"Loading YOLO model from: {model_full_path}")
            device_str = 'cuda' if CUDA_AVAILABLE else 'cpu'
            yolo_model = YOLO(model_full_path)
            yolo_model.to(device_str)
            logger.info(f"YOLO model loaded successfully on {device_str}")
        else:
            logger.warning(f"YOLO model not found at: {model_full_path}")
            logger.warning("YOLO detection will be disabled")
    except Exception as e:
        logger.error(f"Failed to load YOLO model: {str(e)}")
        yolo_model = None
else:
    logger.warning("Ultralytics not available - YOLO detection disabled")

# Statistics
stats = {
    'frames_received': 0,
    'last_frame_time': None,
    'total_bytes': 0,
    'gpu_available': CUDA_AVAILABLE,
    'processing_time_ms': [],
}

@app.route('/infer', methods=['POST'])
def receive_frame():
    """Receive video frame from Flutter app (new format)."""
    try:
        # Check if request is multipart/form-data
        if 'frame' not in request.files:
            return jsonify({'error': 'No frame file provided'}), 400
        
        # Get frame file
        frame_file = request.files['frame']
        if frame_file.filename == '':
            return jsonify({'error': 'No frame file selected'}), 400
        
        # Read image data
        frame_data = frame_file.read()
        
        # Convert to numpy array
        nparr = np.frombuffer(frame_data, np.uint8)
        frame = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
        
        if frame is None:
            return jsonify({'error': 'Failed to decode image'}), 400
        
        # Extract metadata from form fields
        session_id = request.form.get('session_id', 'unknown')
        frame_number = int(request.form.get('frame_number', 0))
        gps_lat = float(request.form.get('gps_lat', 0))
        gps_lon = float(request.form.get('gps_lon', 0))
        gps_accuracy = float(request.form.get('gps_accuracy', 0))
        gps_timestamp = request.form.get('gps_timestamp', datetime.now().isoformat())
        
        # Get bearing and offset values
        bearing = float(request.form.get('bearing', 0.0))  # Vehicle heading in degrees
        left_offset_m = float(request.form.get('left_offset_m', 6.0))  # Default 6m
        right_offset_m = float(request.form.get('right_offset_m', 2.0))  # Default 2m
        
        # Prepare GPS data dict
        gps_data = {
            'latitude': gps_lat,
            'longitude': gps_lon,
            'accuracy': gps_accuracy,
            'timestamp': gps_timestamp,
        }
        
        # Update statistics
        stats['frames_received'] += 1
        stats['last_frame_time'] = datetime.now().isoformat()
        stats['total_bytes'] += len(frame_data)
        
        # Get image dimensions
        image_width = frame.shape[1]
        image_height = frame.shape[0]
        
        # Process frame with GPU using CUDA
        import time
        start_time = time.time()
        
        detections = process_frame_with_gpu(
            frame,
            gps_data=gps_data,
            image_width=image_width,
            image_height=image_height,
            bearing=bearing,
            left_offset_m=left_offset_m,
            right_offset_m=right_offset_m
        )
        
        processing_time = (time.time() - start_time) * 1000  # Convert to ms
        stats['processing_time_ms'].append(processing_time)
        # Keep only last 100 processing times for stats
        if len(stats['processing_time_ms']) > 100:
            stats['processing_time_ms'] = stats['processing_time_ms'][-100:]
        
        gpu_info = ""
        if CUDA_AVAILABLE:
            gpu_info = f", GPU: {torch.cuda.get_device_name(0)}, GPU Memory: {torch.cuda.memory_allocated(0)/1024**2:.1f}MB"
        
        logger.info(f"Frame {frame_number} (session {session_id}) processed: "
                   f"Size: {frame.shape}, Processing: {processing_time:.2f}ms, "
                   f"Detections: {len(detections)}, Device: {'GPU' if CUDA_AVAILABLE else 'CPU'}{gpu_info}")
        
        # New response format
        response = {
            'frame_number': frame_number,
            'detections': detections,
        }
        
        return jsonify(response), 200
        
    except Exception as e:
        logger.error(f"Error processing frame: {str(e)}")
        import traceback
        logger.error(traceback.format_exc())
        return jsonify({'error': str(e)}), 500

def process_frame_with_gpu(
    frame,
    gps_data=None,
    image_width=None,
    image_height=None,
    bearing=0.0,
    left_offset_m=6.0,
    right_offset_m=2.0
):
    """
    Process video frame using YOLO model for street asset detection.
    
    Args:
        frame: OpenCV image (numpy array) in BGR format
        gps_data: Dict with latitude, longitude, accuracy, timestamp
        image_width, image_height: Image dimensions
        bearing: Vehicle heading in degrees (0-360)
        left_offset_m: Offset distance in meters for left side objects
        right_offset_m: Offset distance in meters for right side objects
    
    Returns:
        List of detections with bounding boxes, object types, confidence, and object GPS coordinates
        Format: [{'bbox': [x1, y1, x2, y2], 'object_type': str, 'confidence': float, 
                 'object_latitude': float, 'object_longitude': float}, ...]
    """
    try:
        if yolo_model is None:
            logger.debug("YOLO model not loaded, returning empty detections")
            return []
        
        # YOLO expects RGB format, OpenCV uses BGR
        frame_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
        
        # Run YOLO inference
        # conf: confidence threshold (0.25 default)
        # device: automatically uses GPU if available
        results = yolo_model(frame_rgb, conf=0.25, verbose=False)
        
        detections = []
        
        # Get image dimensions
        frame_height, frame_width = frame.shape[:2]
        if image_width is None:
            image_width = frame_width
        if image_height is None:
            image_height = frame_height
        
        # Parse YOLO results
        for result in results:
            boxes = result.boxes
            if boxes is not None and len(boxes) > 0:
                for box in boxes:
                    # Get bounding box coordinates (xyxy format)
                    x1, y1, x2, y2 = box.xyxy[0].cpu().numpy()
                    
                    # Get confidence score
                    confidence = float(box.conf[0].cpu().numpy())
                    
                    # Get class ID and name
                    class_id = int(box.cls[0].cpu().numpy())
                    class_name = yolo_model.names[class_id] if hasattr(yolo_model, 'names') else f"class_{class_id}"
                    
                    # Convert to relative coordinates (0-1) for Flutter overlay
                    bbox_normalized = [
                            float(x1 / frame_width),   # x1 normalized
                            float(y1 / frame_height), # y1 normalized
                            float(x2 / frame_width),   # x2 normalized
                            float(y2 / frame_height)   # y2 normalized
                    ]
                    
                    # Calculate side: left or right based on bounding box center vs image center
                    bbox_center_x = (x1 + x2) / 2.0
                    image_center_x = frame_width / 2.0
                    is_left_side = bbox_center_x < image_center_x
                    
                    # Calculate perpendicular offset based on bearing
                    # Bearing is in degrees, convert to radians
                    bearing_rad = math.radians(bearing)
                    
                    # Determine offset distance based on side
                    offset_distance = left_offset_m if is_left_side else right_offset_m
                    
                    # Calculate perpendicular offset (perpendicular to bearing direction)
                    # For right side: offset to the right of bearing
                    # For left side: offset to the left of bearing
                    if is_left_side:
                        # Left side: offset to the left (negative east, positive north)
                        offset_north = offset_distance * math.sin(bearing_rad)
                        offset_east = -offset_distance * math.cos(bearing_rad)
                    else:
                        # Right side: offset to the right (positive east, negative north)
                        offset_north = -offset_distance * math.sin(bearing_rad)
                        offset_east = offset_distance * math.cos(bearing_rad)
                    
                    # Calculate object GPS coordinates using offset
                    # Skip detection if GPS data is invalid (don't return detections with invalid GPS)
                    if not gps_data or 'latitude' not in gps_data or 'longitude' not in gps_data:
                        logger.warning("GPS data missing, skipping detection")
                        continue
                    
                    device_lat = gps_data['latitude']
                    device_lon = gps_data['longitude']
                    
                    # Validate GPS coordinates are reasonable (not 0.0, 0.0 which is invalid)
                    if device_lat == 0.0 and device_lon == 0.0:
                        logger.warning("Invalid GPS coordinates (0.0, 0.0), skipping detection")
                        continue
                    
                    # Validate GPS coordinates are within valid range
                    if not (-90 <= device_lat <= 90) or not (-180 <= device_lon <= 180):
                        logger.warning(f"GPS coordinates out of range: ({device_lat}, {device_lon}), skipping detection")
                        continue
                    
                    try:
                        object_lat, object_lon = offset_gps(device_lat, device_lon, offset_north, offset_east)
                        
                        # Round to 10 decimals for maximum precision (same as frontend rounding)
                        object_lat = round(object_lat, 10)
                        object_lon = round(object_lon, 10)
                    except Exception as e:
                        logger.error(f"Failed to calculate object GPS: {e}, skipping detection")
                        continue
                    
                    # Detection format with object GPS coordinates
                    detection = {
                        'bbox': bbox_normalized,
                        'object_type': class_name,
                        'confidence': round(confidence, 3),
                        'object_latitude': object_lat,
                        'object_longitude': object_lon
                    }
                    
                    detections.append(detection)
        
        return detections
        
    except Exception as e:
        logger.error(f"Error in YOLO processing: {str(e)}")
        import traceback
        logger.error(traceback.format_exc())
        return []

@app.route('/api/stats', methods=['GET'])
def get_stats():
    """Get server statistics."""
    avg_processing_time = 0
    if stats['processing_time_ms']:
        avg_processing_time = sum(stats['processing_time_ms']) / len(stats['processing_time_ms'])
    
    gpu_info = {}
    if CUDA_AVAILABLE and TORCH_AVAILABLE:
        gpu_info = {
            'gpu_name': torch.cuda.get_device_name(0),
            'gpu_memory_allocated_mb': round(torch.cuda.memory_allocated(0) / 1024**2, 2),
            'gpu_memory_reserved_mb': round(torch.cuda.memory_reserved(0) / 1024**2, 2),
            'cuda_version': torch.version.cuda,
        }
    
    stats_response = {
        **stats,
        'avg_processing_time_ms': round(avg_processing_time, 2),
        'cuda_available': CUDA_AVAILABLE,
        'processing_device': 'GPU' if CUDA_AVAILABLE else 'CPU',
        **gpu_info,
    }
    # Remove the list from response (too large)
    stats_response.pop('processing_time_ms', None)
    return jsonify(stats_response), 200

@app.route('/api/health', methods=['GET'])
def health_check():
    """Health check endpoint."""
    return jsonify({
        'status': 'healthy',
        'timestamp': datetime.now().isoformat(),
        'cuda_available': CUDA_AVAILABLE,
    }), 200

if __name__ == '__main__':
    print("=" * 50)
    print("Street Detection Backend Server")
    print("=" * 50)
    if TORCH_AVAILABLE:
        print(f"PyTorch Available: {TORCH_AVAILABLE}")
        print(f"CUDA Available: {CUDA_AVAILABLE}")
        if CUDA_AVAILABLE:
            print(f"GPU Device: {torch.cuda.get_device_name(0)}")
        else:
            print("WARNING: Running on CPU - GPU processing disabled")
    else:
        print("PyTorch not installed - Running in CPU mode")
        print("To enable GPU: pip install torch torchvision")
    
    if YOLO_AVAILABLE:
        if yolo_model is not None:
            print(f"YOLO Model: Loaded successfully")
            print(f"Model Path: {MODEL_PATH}")
        else:
            print("WARNING: YOLO model not loaded - detection disabled")
    else:
        print("WARNING: Ultralytics not installed - YOLO detection disabled")
        print("To enable YOLO: pip install ultralytics")
    
    print("=" * 50)
    print("Server starting on http://localhost:8000")
    print("Endpoints:")
    print("  - POST /infer      - Receive video frames (YOLO processed)")
    print("  - GET  /api/stats  - Get server statistics")
    print("  - GET  /api/health - Health check")
    print("=" * 50)
    
    # Run on all interfaces (0.0.0.0) to accept connections from Android/iOS device
    # threaded=True allows handling multiple requests concurrently
    app.run(host='0.0.0.0', port=8000, debug=True, threaded=True)
