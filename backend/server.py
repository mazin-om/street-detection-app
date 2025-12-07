"""
Backend placeholder server for street sign detection.
Receives video frames from the Flutter app and processes them with GPU.
"""

from flask import Flask, request, jsonify
from flask_cors import CORS
import base64
import cv2
import numpy as np
from datetime import datetime
import logging

app = Flask(__name__)
CORS(app)  # Enable CORS for Flutter app

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

# Statistics
stats = {
    'frames_received': 0,
    'last_frame_time': None,
    'total_bytes': 0,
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
        
        # TODO: Process frame with GPU for street sign detection
        # For now, just acknowledge receipt
        logger.info(f"Frame received: {stats['frames_received']} frames, "
                   f"Size: {frame.shape}, Timestamp: {data.get('timestamp', 'N/A')}")
        
        # Placeholder: In the future, this will return detection results
        response = {
            'status': 'success',
            'frame_id': stats['frames_received'],
            'timestamp': datetime.now().isoformat(),
            # TODO: Add detection results here
            'detections': [],
        }
        
        return jsonify(response), 200
        
    except Exception as e:
        logger.error(f"Error processing frame: {str(e)}")
        return jsonify({'error': str(e)}), 500

@app.route('/api/stats', methods=['GET'])
def get_stats():
    """Get server statistics."""
    return jsonify(stats), 200

@app.route('/api/health', methods=['GET'])
def health_check():
    """Health check endpoint."""
    return jsonify({
        'status': 'healthy',
        'timestamp': datetime.now().isoformat(),
    }), 200

if __name__ == '__main__':
    print("=" * 50)
    print("Street Detection Backend Server")
    print("=" * 50)
    print("Server starting on http://localhost:8000")
    print("Endpoints:")
    print("  - POST /api/stream - Receive video frames")
    print("  - GET  /api/stats  - Get server statistics")
    print("  - GET  /api/health - Health check")
    print("=" * 50)
    
    # Run on all interfaces (0.0.0.0) to accept connections from iOS simulator/device
    # threaded=True allows handling multiple requests concurrently
    app.run(host='0.0.0.0', port=8000, debug=True, threaded=True)


