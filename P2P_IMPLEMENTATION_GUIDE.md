# P2P Streaming Module Implementation Guide

## Current State Assessment

### ✅ What's Working
1. **WebRTC Infrastructure**: Basic peer connection setup
2. **Signaling**: ICE candidates, offers, answers over SignalR
3. **Chunk Manager**: Framework for chunk tracking and distribution
4. **Bandwidth Monitor**: Monitoring implementation
5. **Network Mobility**: Detection and state saving

### ❌ What's Missing/Broken
1. **Data Channel**: Not properly used for chunk transfer
2. **Fallback Logic**: No server streaming fallback when P2P fails
3. **Error Handling**: Missing recovery from connection failures
4. **Testing**: No end-to-end testing done
5. **Reliability**: Timeout handling, retry logic incomplete

---

## Priority Fixes (Ordered by Impact)

### Phase 1: Critical (P2P Video Transfer)

#### 1.1 Enhance WebRTC Service with Data Channel
**File**: `frontend/lib/features/rooms/data/services/webrtc_service.dart`

**Changes Needed**:
- Add DataChannel creation and management
- Implement chunk serialization (JSON metadata + binary data)
- Add `requestChunk()` method
- Add `sendChunk()` method
- Add `onChunkRequested` callback
- Add `onChunkReceived` callback
- Add `waitForDataChannelOpen()` method

**Code Pattern**:
```dart
// DataChannel for chunk transfer
RTCDataChannel? _dataChannel;

Future<void> createDataChannel(String connectionId) async {
  _dataChannel = await peerConnection.createDataChannel(
    'chunks', 
    RTCDataChannelInit(ordered: true)
  );
  _setupDataChannelListeners();
}

Future<bool> waitForDataChannelOpen({
  required Duration timeout,
}) async {
  final startTime = DateTime.now();
  while (_dataChannel?.state != RTCDataChannelState.RTCDataChannelOpen) {
    if (DateTime.now().difference(startTime) > timeout) {
      return false;
    }
    await Future.delayed(Duration(milliseconds: 100));
  }
  return true;
}
```

#### 1.2 Implement Chunk Transfer Protocol
**Add to WebRTC Service**:
```dart
Future<void> sendChunk(int chunkIndex, Uint8List data) async {
  if (_dataChannel?.state != RTCDataChannelState.RTCDataChannelOpen) {
    throw Exception('Data channel not open');
  }
  
  // Metadata: first 4 bytes = chunk index (uint32)
  final metadata = ByteData(4);
  metadata.setUint32(0, chunkIndex, Endian.big);
  
  // Send metadata + data as single message
  final message = Uint8List.fromList([
    ...metadata.buffer.asUint8List(),
    ...data,
  ]);
  
  _dataChannel!.send(RTCDataChannelMessage.fromBinary(message));
}

Future<void> requestChunk(int chunkIndex) async {
  if (_dataChannel?.state != RTCDataChannelState.RTCDataChannelOpen) {
    throw Exception('Data channel not open');
  }
  
  // Send request as JSON string
  final request = jsonEncode({'type': 'chunk_request', 'index': chunkIndex});
  _dataChannel!.send(RTCDataChannelMessage(request));
}
```

#### 1.3 Add DataChannel Message Parsing
```dart
void _setupDataChannelListeners() {
  _dataChannel?.onMessage = (RTCDataChannelMessage message) {
    if (message.text != null) {
      // Text message = chunk request
      _handleChunkRequest(message.text!);
    } else if (message.binary != null) {
      // Binary message = chunk data
      _handleChunkData(message.binary!);
    }
  };
}

void _handleChunkData(Uint8List message) {
  // Parse chunk index (first 4 bytes)
  final chunkIndex = ByteData.sublistView(message, 0, 4)
    .getUint32(0, Endian.big);
  
  // Extract chunk data (rest of message)
  final chunkData = message.sublist(4);
  
  // Trigger callback
  onChunkReceived?.call(chunkIndex, chunkData);
}

void _handleChunkRequest(String jsonRequest) {
  try {
    final request = jsonDecode(jsonRequest);
    if (request['type'] == 'chunk_request') {
      final chunkIndex = request['index'] as int;
      onChunkRequested?.call(chunkIndex);
    }
  } catch (e) {
    print('Error parsing chunk request: $e');
  }
}
```

---

### Phase 2: Fallback & Error Handling

#### 2.1 Implement Fallback to Server Streaming
**File**: `frontend/lib/features/rooms/data/services/p2p_chunk_manager.dart`

**Add method**:
```dart
Future<Uint8List?> getChunk(int chunkIndex) async {
  // Try local cache first
  if (_localChunks.containsKey(chunkIndex)) {
    return _localChunks[chunkIndex];
  }
  
  // Try P2P from host
  if (!isHost && webrtcService != null) {
    print('Trying P2P for chunk $chunkIndex...');
    final chunk = await requestChunkFromPeer('host', chunkIndex);
    if (chunk != null) {
      _storeChunk(chunkIndex, chunk);
      return chunk;
    }
  }
  
  // Fallback to server streaming
  print('P2P failed, falling back to server for chunk $chunkIndex');
  final chunk = await _downloadChunkFromServer(chunkIndex);
  if (chunk != null) {
    _storeChunk(chunkIndex, chunk);
    return chunk;
  }
  
  return null;
}
```

#### 2.2 Add Connection Failure Recovery
**File**: `frontend/lib/features/rooms/data/services/webrtc_service.dart`

**Add retry logic**:
```dart
Future<void> _createPeerConnectionWithRetry(
  String connectionId, {
  int maxRetries = 3,
}) async {
  int attempts = 0;
  
  while (attempts < maxRetries) {
    try {
      final pc = await _createPeerConnection(connectionId);
      _peerConnections[connectionId] = pc;
      return;
    } catch (e) {
      attempts++;
      print('Connection attempt $attempts failed: $e');
      
      if (attempts < maxRetries) {
        await Future.delayed(Duration(seconds: 2 * attempts)); // Exponential backoff
      }
    }
  }
  
  print('Failed to create peer connection after $maxRetries attempts');
  throw Exception('Could not establish peer connection');
}
```

---

### Phase 3: Mobility Management Enhancements

#### 3.1 Seamless Playback During Network Switch
**File**: `frontend/lib/features/rooms/data/services/network_mobility_service.dart`

**Add method**:
```dart
/// Recommend quality based on network type
String getRecommendedQuality() {
  switch (_currentConnection) {
    case ConnectivityResult.wifi:
    case ConnectivityResult.ethernet:
      return '1080p'; // Highest quality on fast networks
    case ConnectivityResult.mobile:
      return '480p'; // Medium quality on mobile
    case ConnectivityResult.vpn:
      return '360p'; // Lower quality on VPN
    default:
      return '360p';
  }
}

/// Check if network quality degraded
bool hasQualityDegraded() {
  if (_currentConnection == ConnectivityResult.mobile) {
    return true; // Usually lower quality
  }
  return false;
}
```

#### 3.2 Auto-Resume Playback
**File**: `frontend/lib/features/rooms/presentation/screens/room_detail_screen.dart`

**In `_networkMobility.onConnected` callback**:
```dart
_networkMobility.onConnected = () async {
  print('🔌 Network reconnected');
  
  // Restore playback state
  final position = _networkMobility.getLastPosition();
  final wasPlaying = _networkMobility.wasPlaying() ?? false;
  
  if (position != null) {
    print('Resuming playback from ${position.toStringAsFixed(1)}s');
    await _chewieController.seekTo(Duration(seconds: position.toInt()));
    
    if (wasPlaying) {
      _chewieController.play();
    }
  }
};
```

---

## Implementation Checklist

### Priority 1 (This Sprint)
- [ ] Enhance WebRTC with DataChannel for chunk transfer
- [ ] Implement `sendChunk()` and `requestChunk()` methods
- [ ] Add chunk data parsing from binary messages
- [ ] Test peer-to-peer chunk transfer
- [ ] Implement fallback to server streaming

### Priority 2 (Next Sprint)
- [ ] Add connection error recovery with retries
- [ ] Implement exponential backoff for failed connections
- [ ] Complete mobility management with auto-resume
- [ ] Add quality switching during network changes
- [ ] End-to-end testing of P2P streaming

### Priority 3 (Future)
- [ ] Implement load balancing algorithms
- [ ] Add flash crowd mitigation
- [ ] Implement caching strategies
- [ ] Add peer logging system

---

## Testing Plan

### Unit Tests
1. WebRTC DataChannel message serialization/deserialization
2. Chunk request/response protocol
3. Fallback logic when P2P unavailable
4. Network state changes and recovery

### Integration Tests
1. Two peers connecting and transferring chunks
2. Host downloading video while streaming to members
3. Member network disconnection and reconnection
4. Quality switching during network changes
5. Fallback to server when P2P fails

### Manual Testing
1. WiFi to mobile data switch
2. Brief network disconnection (airplane mode toggle)
3. P2P transfer with bandwidth monitoring
4. Multiple members joining and receiving chunks

---

## Files to Modify

1. **frontend/lib/features/rooms/data/services/webrtc_service.dart** ← START HERE
   - Add DataChannel support
   - Implement chunk transfer protocol
   - Add error handling

2. **frontend/lib/features/rooms/data/services/p2p_chunk_manager.dart**
   - Add fallback logic to `getChunk()`
   - Implement retry mechanism

3. **frontend/lib/features/rooms/data/services/network_mobility_service.dart**
   - Add quality recommendation method
   - Improve state saving/restoration

4. **frontend/lib/features/rooms/presentation/screens/room_detail_screen.dart**
   - Integrate auto-resume on reconnection
   - Add quality switching UI

5. **backend/SwiftShare/SwiftShareAp/Hubs/RoomHub.cs**
   - Add fallback stream serving endpoint

---

## Success Metrics

- P2P chunk transfer working end-to-end (Host → Member via WebRTC)
- Fallback to server streaming when P2P unavailable
- Network mobility handling (WiFi ↔ Mobile switches work)
- No video interruption during network changes
- Bandwidth monitoring showing P2P vs Server ratio

