"""
Backend server for street sign detection with CUDA GPU processing.
Receives video frames from the Flutter app and processes them with GPU.
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
import base64
import cv2
import numpy as np
from datetime import datetime
import logging
from coordinate_calculator import calculate_sign_gps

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
MODEL_PATH = 'models/best.pt'  # Relative to backend directory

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

@app.route('/api/stream', methods=['POST'])
def receive_frame():
    """Receive video frame from Flutter app."""
    try:
        data = request.get_json()
        
        if not data or 'frame' not in data:
            return jsonify({'error': 'No frame data provided'}), 400
        
        # Decode base64 image
        frame_data = base64.b64decode(data['frame'])
        
        # Convert to numpy array
        nparr = np.frombuffer(frame_data, np.uint8)
        frame = cv2.imdecode(nparr, cv2.IMREAD_COLOR)
        
        if frame is None:
            return jsonify({'error': 'Failed to decode image'}), 400
        
        # Update statistics
        stats['frames_received'] += 1
        stats['last_frame_time'] = datetime.now().isoformat()
        stats['total_bytes'] += len(frame_data)
        
        # Extract metadata
        gps_data = data.get('gps')
        orientation_data = data.get('orientation')
        camera_calibration = data.get('camera_calibration', {})
        lidar_depth = data.get('lidar_depth')
        image_width = data.get('image_width', frame.shape[1])
        image_height = data.get('image_height', frame.shape[0])
        
        # Process frame with GPU using CUDA
        import time
        start_time = time.time()
        
        detections = process_frame_with_gpu(
            frame,
            gps_data=gps_data,
            orientation_data=orientation_data,
            camera_calibration=camera_calibration,
            lidar_depth=lidar_depth,
            image_width=image_width,
            image_height=image_height
        )
        
        processing_time = (time.time() - start_time) * 1000  # Convert to ms
        stats['processing_time_ms'].append(processing_time)
        # Keep only last 100 processing times for stats
        if len(stats['processing_time_ms']) > 100:
            stats['processing_time_ms'] = stats['processing_time_ms'][-100:]
        
        gpu_info = ""
        if CUDA_AVAILABLE:
            gpu_info = f", GPU: {torch.cuda.get_device_name(0)}, GPU Memory: {torch.cuda.memory_allocated(0)/1024**2:.1f}MB"
        
        logger.info(f"Frame {stats['frames_received']} processed: "
                   f"Size: {frame.shape}, Processing: {processing_time:.2f}ms, "
                   f"Detections: {len(detections)}, Device: {'GPU' if CUDA_AVAILABLE else 'CPU'}{gpu_info}")
        
        response = {
            'status': 'success',
            'frame_id': stats['frames_received'],
            'timestamp': datetime.now().isoformat(),
            'detections': detections,
            'processing_time_ms': round(processing_time, 2),
            'gpu_used': CUDA_AVAILABLE,
        }
        
        return jsonify(response), 200
        
    except Exception as e:
        logger.error(f"Error processing frame: {str(e)}")
        return jsonify({'error': str(e)}), 500

def process_frame_with_gpu(
    frame,
    gps_data=None,
    orientation_data=None,
    camera_calibration=None,
    lidar_depth=None,
    image_width=None,
    image_height=None
):
    """
    Process video frame using YOLO model for street asset detection.
    Calculates GPS coordinates for each detection if metadata is available.
    
    Args:
        frame: OpenCV image (numpy array) in BGR format
        gps_data: Dict with latitude, longitude, altitude
        orientation_data: Dict with heading, pitch, roll
        camera_calibration: Dict with fx, fy, cx, cy
        lidar_depth: LiDAR depth in meters (optional)
        image_width, image_height: Image dimensions
    
    Returns:
        List of detections with bounding boxes, classes, confidence, and GPS coordinates
        Format: [{'bbox': [x1, y1, x2, y2], 'class': str, 'confidence': float, 
                 'gps_latitude': float, 'gps_longitude': float, 'gps_altitude': float, 
                 'depth': float}, ...]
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
        
        # Check if we have enough data for GPS calculation
        can_calculate_gps = (
            gps_data is not None and
            orientation_data is not None and
            camera_calibration is not None and
            'latitude' in gps_data and
            'longitude' in gps_data
        )
        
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
                    
                    detection = {
                        'bbox': bbox_normalized,
                        'class': class_name,
                        'class_id': class_id,
                        'confidence': round(confidence, 3)
                    }
                    
                    # Calculate GPS coordinates if we have the required data
                    if can_calculate_gps:
                        try:
                            # Get depth for this specific detection's center pixel
                            # If global lidar_depth provided, use it; otherwise use default
                            detection_depth = lidar_depth
                            
                            # Calculate center pixel for this detection
                            center_x_pixel = int((bbox_normalized[0] + bbox_normalized[2]) / 2.0 * image_width)
                            center_y_pixel = int((bbox_normalized[1] + bbox_normalized[3]) / 2.0 * image_height)
                            
                            # Note: For per-detection depth, we'd need depth map from client
                            # For now, use provided depth or default
                            
                            gps_result = calculate_sign_gps(
                                bbox_normalized=bbox_normalized,
                                image_width=image_width,
                                image_height=image_height,
                                camera_calibration=camera_calibration,
                                device_gps=gps_data,
                                device_orientation=orientation_data,
                                depth=detection_depth,
                                default_depth=50.0  # Default 50m if no depth available
                            )
                            
                            if gps_result:
                                detection.update(gps_result)
                                logger.debug(f"GPS calculated for {class_name}: lat={gps_result.get('gps_latitude'):.6f}, lon={gps_result.get('gps_longitude'):.6f}, depth={gps_result.get('depth'):.1f}m")
                        except Exception as e:
                            logger.warning(f"Failed to calculate GPS for detection: {str(e)}")
                    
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
    print("  - POST /api/stream - Receive video frames (YOLO processed)")
    print("  - GET  /api/stats  - Get server statistics")
    print("  - GET  /api/health - Health check")
    print("=" * 50)
    
    # Run on all interfaces (0.0.0.0) to accept connections from iOS simulator/device
    # threaded=True allows handling multiple requests concurrently
    app.run(host='0.0.0.0', port=8000, debug=True, threaded=True)
