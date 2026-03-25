# P2P Streaming Module - Integration & Testing Plan

## Current Implementation Status

### ✅ Already Implemented
1. **WebRTC Service** (`webrtc_service.dart`)
   - DataChannel creation and management
   - `sendChunk(chunkIndex, data)` method
   - `requestChunk(chunkIndex)` method
   - `onChunkRequested` callback
   - `onChunkReceived` callback
   - `waitForDataChannelOpen()` method
   - Message serialization/deserialization

2. **P2P Chunk Manager** (`p2p_chunk_manager.dart`)
   - Chunk tracking and storage
   - Peer availability tracking (_peerChunks)
   - Fallback to server streaming (`_tryGetChunkFromPeer()`)
   - Download statistics
   - P2P ratio calculation

3. **Network Mobility** (`network_mobility_service.dart`)
   - Connection type detection (WiFi, Mobile, Ethernet)
   - Network change detection
   - Playback state saving/restoration
   - Connection quality assessment

4. **Bandwidth Monitor** (`bandwidth_monitor.dart`)
   - Bandwidth measurement
   - Quality recommendation based on speed
   - Weighted average calculation

### 🔧 What Needs Testing/Debugging
1. **End-to-end P2P Transfer** - Code exists but needs verification
2. **Fallback Logic** - Should work but needs testing
3. **Error Recovery** - Connection timeout handling
4. **Network Switching** - Needs verification in real scenarios

---

## Testing Checklist

### Unit Tests

#### 1. WebRTC DataChannel Message Format
```dart
void testChunkDataFormat() {
  // Test 1: Verify chunk data serialization
  final chunkIndex = 5;
  final chunkData = Uint8List.fromList([1, 2, 3, 4, 5]);
  
  // Expected format:
  // Bytes 0-3: ChunkIndex (uint32, big-endian)
  // Bytes 4+: ChunkData
  
  final message = _serializeChunk(chunkIndex, chunkData);
  expect(message.length, 4 + chunkData.length);
  expect(message.sublist(0, 4), encodeUint32(chunkIndex));
  expect(message.sublist(4), chunkData);
}
```

#### 2. Chunk Request Protocol
```dart
void testChunkRequestFormat() {
  // Test: Verify chunk request JSON format
  final request = {'type': 'chunk_request', 'index': 10};
  final json = jsonEncode(request);
  
  final decoded = jsonDecode(json);
  expect(decoded['type'], 'chunk_request');
  expect(decoded['index'], 10);
}
```

#### 3. Fallback Mechanism
```dart
void testFallbackToServer() {
  // Test: When P2P fails, should fall back to server
  // Given: P2P returns null
  // When: downloadNextChunk() is called
  // Then: Should call _downloadChunkFromServer()
}
```

### Integration Tests

#### 1. Host-to-Member Chunk Transfer
**Scenario**: Host downloads video, shares chunks with member

**Steps**:
1. Create two RoomDetailScreen instances (simulated)
2. Connect WebRTC between them
3. Trigger chunk download on member
4. Verify host sends chunk via DataChannel
5. Verify member receives and stores chunk

**Expected Result**: Chunk transferred successfully via P2P

#### 2. P2P Fallback to Server
**Scenario**: WebRTC data channel fails, should fall back to server

**Steps**:
1. Setup P2P connection
2. Close data channel (simulate failure)
3. Try to download chunk
4. Verify fallback to server streaming
5. Verify chunk still downloaded

**Expected Result**: Chunk downloaded from server, not P2P

#### 3. Network Switch (WiFi → Mobile)
**Scenario**: User switches from WiFi to mobile during playback

**Steps**:
1. Start playback on WiFi (1080p recommended)
2. Simulate network change to mobile
3. Verify connection saved state
4. Verify quality recommendation changes to 480p
5. Verify playback can resume
6. Reconnect and verify quality adjustment

**Expected Result**: Playback quality adjusts, no interruption

#### 4. Network Disconnection & Reconnection
**Scenario**: Temporary network loss and recovery

**Steps**:
1. Playing video on WiFi
2. Simulate full disconnection
3. Verify playback state saved
4. Simulate reconnection
5. Verify auto-resume from saved position
6. Verify both audio/video continue

**Expected Result**: Seamless resume without user action

#### 5. Multiple Members with Limited Bandwidth
**Scenario**: Host bandwidth monitor detects slow network with 2+ members

**Steps**:
1. Simulate host downloading video (1080p)
2. Add 2 member peers requesting chunks
3. Monitor bandwidth as requests increase
4. Verify quality recommendation drops to 720p
5. Verify P2P ratio tracking increases

**Expected Result**: Load balanced across peers, bandwidth optimized

---

## Debugging Guide

### Issue 1: P2P Chunks Not Transferring
**Symptoms**: Members always fallback to server, never get chunks from host

**Debug Steps**:
1. Check WebRTC DataChannel state
   ```dart
   print('DataChannel open: ${_webrtcService.hasOpenDataChannel}');
   ```
2. Verify callbacks are registered
   ```dart
   print('onChunkRequested set: ${_webrtcService.onChunkRequested != null}');
   print('onChunkReceived set: ${_webrtcService.onChunkReceived != null}');
   ```
3. Monitor messages in DataChannel
   ```dart
   // Add logging in _handleDataChannelMessage()
   ```
4. Check chunk availability on host
   ```dart
   print('Host available chunks: ${_chunkManager.getAvailableChunks()}');
   ```

### Issue 2: Network Switch Causes Freezing
**Symptoms**: Video freezes when switching from WiFi to mobile

**Debug Steps**:
1. Verify NetworkMobilityService detects change
   ```dart
   print('Current connection: ${_networkMobility.currentConnection}');
   ```
2. Check quality recommendation updates
   ```dart
   print('Recommended quality: ${_networkMobility.getRecommendedQuality()}');
   ```
3. Verify HLS player quality switching
   ```dart
   await _hlsService.switchQuality(recommendedQuality);
   ```
4. Check buffer state during transition
   ```dart
   print('Buffer position: ${_chewieController.videoPlayerController?.value.duration}');
   ```

### Issue 3: Fallback Not Triggering
**Symptoms**: P2P times out but fallback doesn't happen

**Debug Steps**:
1. Check timeout duration
   ```dart
   // In p2p_chunk_manager.dart, line 176
   const Duration(seconds: 5) // Timeout for P2P
   ```
2. Verify exception handling
   ```dart
   // Check _tryGetChunkFromPeer returns null properly
   ```
3. Monitor server download fallback
   ```dart
   // Should see "Falling back to server" message
   ```

---

## Real-World Testing Scenarios

### Test 1: Campus Network Congestion
**Goal**: Verify P2P helps during high server load

**Setup**:
- Start application in campus network
- Have multiple users watching same video
- Monitor P2P ratio vs server downloads

**Expected**: P2P ratio > 30% when multiple users active

### Test 2: Mobile Network Mobility
**Goal**: Test WiFi → mobile data switching

**Setup**:
- Start video on WiFi
- Mid-playback, turn off WiFi (enable airplane mode)
- Connect to mobile data
- Continue watching

**Expected**: Video resumes without manual action

### Test 3: Peer Connection Failure
**Goal**: Test fallback when peer unavailable

**Setup**:
- Start as member requesting chunks from host
- Have host disconnect suddenly
- Monitor chunk retrieval

**Expected**: Falls back to server, continues smoothly

### Test 4: Bandwidth Monitoring
**Goal**: Verify quality adjusts with bandwidth

**Setup**:
- Monitor bandwidth monitor values
- Throttle network (use Chrome DevTools or Network Link Conditioner)
- Watch quality recommendations change

**Expected**: 
- > 4.5 Mbps → 1080p
- 2-4.5 Mbps → 720p
- 1-2 Mbps → 480p
- < 1 Mbps → 360p

---

## Logs to Monitor

### Enable Debug Logging
```dart
// In WebRTC Service
print('📡 WebRTC: [message]');

// In P2P Chunk Manager
print('📦 [message]');

// In Network Mobility
print('🌐 NetworkMobility: [message]');

// In Bandwidth Monitor
print('📊 Bandwidth: [message]');
```

### Key Log Patterns to Watch
1. **Successful P2P Transfer**:
   ```
   📡 HOST: Chunk request callback triggered for chunk 5
   📤 HOST: Found chunk 5 (262144 bytes) - sending now...
   ✅ HOST: Successfully sent chunk 5 to member
   
   📥 MEMBER: onChunkReceived callback triggered for chunk 5
   📥 MEMBER: Received chunk 5 from peer (262144 bytes)
   ```

2. **Fallback to Server**:
   ```
   ⬇️ Chunk 10: Falling back to server
   📥 Downloaded from server (262144 bytes)
   ```

3. **Network Switch**:
   ```
   🔄 NetworkMobility: Connection changed from WiFi to Mobile Data
   🌐 NetworkMobility: Network switched from WiFi to Mobile Data
   🎯 Recommended quality: 480p
   ```

4. **Connection Recovery**:
   ```
   ⚠️ NetworkMobility: Network disconnected
   💾 NetworkMobility: Saved playback state - Position: 45.5s, Playing: true
   ✅ NetworkMobility: Network reconnected
   🔄 Resuming playback from 45.5s
   ```

---

## Next Steps (Implementation Order)

### Week 1: Integration & Bug Fixing
- [ ] Run all debug logs from section above
- [ ] Fix any P2P transfer issues found
- [ ] Verify fallback mechanism works
- [ ] Test error recovery scenarios

### Week 2: Network Mobility Testing
- [ ] Test WiFi to mobile switching
- [ ] Test network disconnection scenarios
- [ ] Verify state saving and resuming
- [ ] Test quality adjustment

### Week 3: Performance Testing
- [ ] Monitor bandwidth efficiency
- [ ] Track P2P ratio improvement
- [ ] Load test with multiple members
- [ ] Battery usage (mobile)

### Week 4: Documentation & Optimization
- [ ] Document findings
- [ ] Optimize timeouts and retries
- [ ] Clean up debug logs
- [ ] Prepare for production

---

## Success Criteria

✅ **Module 6.3 (P2P Streaming): 100% Complete**
- [ ] Host can stream chunks to members
- [ ] Fallback works when P2P unavailable
- [ ] Error recovery handles failures
- [ ] P2P ratio > 20% in multi-peer scenario
- [ ] No data loss or corruption
- [ ] End-to-end tests passing

✅ **Module 6.6 (Mobility Management): 90% Complete**
- [ ] Network changes detected automatically
- [ ] Playback resumes from saved position
- [ ] Quality adjusts based on network type
- [ ] No service interruption on network switch
- [ ] Works with both WiFi and mobile data

✅ **Overall P2P System: Functional**
- [ ] Logs show successful chunk transfers
- [ ] P2P reduces server load
- [ ] System handles failures gracefully
- [ ] Performance meets requirements

