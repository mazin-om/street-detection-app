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

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter app

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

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
        
        # Process frame with GPU using CUDA
        import time
        start_time = time.time()
        
        detections = process_frame_with_gpu(frame)
        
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

def process_frame_with_gpu(frame):
    """
    Process video frame using CUDA GPU for street sign detection.
    
    Args:
        frame: OpenCV image (numpy array)
    
    Returns:
        List of detections with bounding boxes and confidence scores
    """
    try:
        # Convert frame to tensor and move to GPU
        if TORCH_AVAILABLE and CUDA_AVAILABLE:
            # Convert BGR to RGB (OpenCV uses BGR, PyTorch uses RGB)
            frame_rgb = cv2.cvtColor(frame, cv2.COLOR_BGR2RGB)
            
            # Normalize and convert to tensor
            frame_tensor = torch.from_numpy(frame_rgb).float()
            frame_tensor = frame_tensor.permute(2, 0, 1)  # HWC to CHW
            frame_tensor = frame_tensor / 255.0  # Normalize to [0, 1]
            frame_tensor = frame_tensor.unsqueeze(0)  # Add batch dimension
            
            # Move to GPU
            frame_tensor = frame_tensor.to(DEVICE)
            
            # Verify tensor is on GPU
            if frame_tensor.device.type == 'cuda':
                logger.debug(f"Frame tensor moved to GPU: {torch.cuda.get_device_name(0)}")
            
            # TODO: Add your actual model inference here
            # Example structure:
            # model = load_your_model()
            # model.eval()
            # with torch.no_grad():
            #     outputs = model(frame_tensor)
            #     detections = parse_detections(outputs)
            
            # For now, return empty detections (placeholder)
            # You can add actual YOLO, SSD, or custom model here
            detections = []
            
            # Example: Basic edge detection on GPU as demonstration
            # Convert back to numpy for OpenCV operations
            frame_gpu = frame_tensor.squeeze(0).cpu().numpy()
            frame_gpu = (frame_gpu * 255).astype(np.uint8)
            frame_gpu = frame_gpu.transpose(1, 2, 0)  # CHW to HWC
            frame_gpu = cv2.cvtColor(frame_gpu, cv2.COLOR_RGB2BGR)
            
            # You can add actual detection logic here
            # For example, using a pre-trained model:
            # detections = detect_street_signs(frame_gpu)
            
        else:
            # Fallback to CPU processing
            logger.warning("CUDA not available, using CPU processing")
            detections = []
        
        return detections
        
    except Exception as e:
        logger.error(f"Error in GPU processing: {str(e)}")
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
    print("=" * 50)
    print("Server starting on http://localhost:8000")
    print("Endpoints:")
    print("  - POST /api/stream - Receive video frames (GPU processed)")
    print("  - GET  /api/stats  - Get server statistics")
    print("  - GET  /api/health - Health check")
    print("=" * 50)
    
    # Run on all interfaces (0.0.0.0) to accept connections from iOS simulator/device
    # threaded=True allows handling multiple requests concurrently
    app.run(host='0.0.0.0', port=8000, debug=True, threaded=True)
