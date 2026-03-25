# Module 6.6: Mobility Management - Testing Guide

## Overview
This guide provides comprehensive testing procedures for Module 6.6 (Mobility Management). The module enables seamless video streaming across network transitions (WiFi ↔ Cellular).

## Implementation Status
- **Backend**: ✅ Connection recovery logic in place
- **Frontend**: ✅ Network change detection implemented
- **Status**: Ready for comprehensive testing

## Components

### 1. Network Change Service (`network_change_service.dart`)
**Features:**
- Detects network connectivity changes (WiFi, Mobile, Ethernet, None)
- Tracks connectivity state transitions
- Triggers callbacks for reconnection handling
- Monitors network type changes

**Key Methods:**
- `initialize()` - Start monitoring network changes
- `onNetworkReconnected` - Callback when reconnected
- `onNetworkDisconnected` - Callback when disconnected
- `onNetworkChanged` - Callback for any network change

### 2. Network Mobility Service (`network_mobility_service.dart`)
**Features:**
- Manages P2P connection recovery during network changes
- Handles WebRTC ICE candidate refresh
- Manages SignalR reconnection
- Tracks session continuity

**Key Methods:**
- `startMonitoring()` - Begin monitoring for network changes
- `handleNetworkChange()` - React to network transitions
- `refreshP2PConnections()` - Reinitiate WebRTC connections
- `resumeStreaming()` - Resume video playback

## Testing Scenarios

### Test 1: WiFi to Mobile Network Switch
**Objective:** Verify seamless transition from WiFi to cellular data

**Procedure:**
1. Start video streaming on WiFi network
2. Note the connection type and bitrate
3. Disable WiFi (Settings → WiFi → Off)
4. Wait 5-10 seconds
5. Verify mobile data kicks in
6. Check video continues playing (may buffer briefly)

**Expected Results:**
- ✅ Video pauses/buffers briefly (< 5 seconds)
- ✅ Playback resumes on mobile data
- ✅ Quality may adjust downward (adaptive bitrate)
- ✅ No crash or reconnection error
- ✅ SignalR connection reestablished
- ✅ P2P connections refreshed

**Logs to Check:**
```
🌐 Network Change Service: Connectivity changed!
✅ Network Change Service: RECONNECTED!
🔄 P2P connection refreshed
✅ Video streaming resumed
```

---

### Test 2: Mobile to WiFi Network Switch
**Objective:** Verify smooth transition from cellular to WiFi

**Procedure:**
1. Start streaming on mobile data
2. Record bitrate and quality
3. Enable WiFi (Settings → WiFi → Select Network)
4. Wait for connection to establish
5. Observe quality improvement

**Expected Results:**
- ✅ Minimal buffering during switch
- ✅ Quality improves to higher bitrate
- ✅ P2P bandwidth increases
- ✅ No loss of video continuity
- ✅ Chat/collaboration features remain responsive

---

### Test 3: Network Disconnection & Reconnection
**Objective:** Verify graceful handling of temporary network loss

**Procedure:**
1. Start streaming over WiFi or mobile
2. Enable Airplane Mode (Settings → Airplane Mode → On)
3. Wait 15 seconds (no network)
4. Disable Airplane Mode
5. Verify network reconnects

**Expected Results:**
- ✅ Video pauses gracefully (no crash)
- ✅ Reconnection notification appears (optional)
- ✅ Video resumes within 10 seconds
- ✅ No data corruption in chat/P2P state
- ✅ SignalR hub reconnects automatically

**Timeout Handling:**
- If no reconnection within 30 seconds, show "Reconnecting..." UI
- After 60 seconds, show "Connection Lost" with retry button

---

### Test 4: Rapid Network Switches
**Objective:** Verify stability under unstable network conditions

**Procedure:**
1. Start streaming on WiFi
2. Rapidly toggle between WiFi and mobile:
   - Turn WiFi off (2 seconds)
   - Turn WiFi on (5 seconds)
   - Repeat 3-5 times
3. Monitor for crashes or corruption

**Expected Results:**
- ✅ App remains stable throughout
- ✅ No crash after multiple switches
- ✅ Graceful fallback to available network
- ✅ Video quality adjusts dynamically
- ✅ No SignalR errors in logs

---

### Test 5: Latency & Bandwidth Adaptation
**Objective:** Verify automatic quality adjustment based on network

**Procedure:**
1. Start streaming on WiFi (monitor bitrate using bandwidth monitor)
2. Move to area with weak WiFi signal
3. Observe quality downgrade over 10-20 seconds
4. Move to strong signal area
5. Observe quality upgrade

**Expected Results:**
- ✅ Quality downgrade within 20 seconds of signal loss
- ✅ Quality upgrade within 20 seconds of signal recovery
- ✅ Bitrate changes match BandwidthMonitor recommendations
- ✅ No buffering during transitions
- ✅ Smooth playback maintained

**Monitor:**
- Use BandwidthMonitor logs: `📊 Available bandwidth: X.XX Mbps`
- HLS quality selection: `📺 Switched to quality: XXX`

---

### Test 6: P2P Peer Recovery
**Objective:** Verify peer connections survive network transitions

**Procedure:**
1. Join a multi-peer video room
2. Note active P2P peers
3. Perform network switch (WiFi ↔ Mobile)
4. Verify peers remain connected
5. Check peer bitrate/chunk distribution

**Expected Results:**
- ✅ Peer connections reestablish after network change
- ✅ ICE candidates refresh automatically
- ✅ Chunk distribution resumes
- ✅ No broken WebRTC connections
- ✅ Audio/video sync maintained

**Verification:**
```
// Check peer connection status
ContentPeerTracker logs:
✅ WebRTC connection established to peer X
🔄 ICE candidates refreshed
📊 Resumed chunk distribution
```

---

### Test 7: Session Persistence
**Objective:** Verify user session survives network transitions

**Procedure:**
1. Login to app on WiFi
2. Join a video room
3. Start sharing content or recording
4. Perform network switch
5. Verify session remains active

**Expected Results:**
- ✅ Auth token remains valid
- ✅ Room session preserved
- ✅ Room host status maintained if applicable
- ✅ Recording continues (if applicable)
- ✅ Chat history preserved
- ✅ No forced logout

---

### Test 8: Background Network Change
**Objective:** Verify graceful handling of network changes while app is backgrounded

**Procedure:**
1. Start streaming
2. Press home button (app goes to background)
3. Toggle WiFi off/on
4. Bring app back to foreground
5. Verify state recovery

**Expected Results:**
- ✅ App resumes in correct state
- ✅ Network status synced
- ✅ Video resumes playback or shows reconnecting
- ✅ No duplicate connections
- ✅ Battery/data usage reasonable

---

## Testing Checklist

### Device Setup
- [ ] Android device with WiFi capability
- [ ] WiFi network available
- [ ] Mobile data plan available
- [ ] Backend server running (`192.168.100.28:5209`)
- [ ] Logcat accessible for debugging

### Pre-Testing
- [ ] Clear app cache (Settings → Apps → SwiftShare → Storage → Clear Cache)
- [ ] Force stop previous instances
- [ ] Ensure backend is ready
- [ ] Test basic connectivity before mobility tests

### Test Execution
- [ ] Document network conditions (signal strength, latency)
- [ ] Note any timing information
- [ ] Capture logs for failures
- [ ] Record any UI glitches or delays
- [ ] Test with 2+ devices simultaneously

### Post-Testing
- [ ] Collect logs via `adb logcat > mobility_test_YYYY-MM-DD.log`
- [ ] Document any failures or edge cases found
- [ ] Note performance metrics (latency, quality)
- [ ] Verify app stability over 30+ minute sessions

---

## Debugging Logs

### Key Log Patterns to Monitor

**Network Change Detection:**
```
🌐 Network Change Service: Connectivity changed!
🌐 Previous: [ConnectivityResult.wifi]
🌐 Current: [ConnectivityResult.mobile]
```

**P2P Recovery:**
```
🔄 Network change detected - refreshing P2P connections
📡 Requesting ICE candidates refresh
✅ P2P connection reestablished to peer: peer_id_X
```

**SignalR Reconnection:**
```
🔌 SignalR disconnected
🔄 Attempting reconnection...
✅ SignalR connected
```

**Bandwidth Adjustment:**
```
📊 Available bandwidth: 25.50 Mbps
💡 Recommended quality: 1080p
📺 Switching to quality: 1080p
```

### Collecting Logs
```bash
# Real-time logs
adb logcat | grep -E "Network Change|P2P|SignalR|Bandwidth"

# Save to file
adb logcat > mobility_logs.txt &

# Filter for errors
adb logcat | grep -E "❌|⚠️|ERROR"

# Stop logging
kill $!
```

---

## Performance Benchmarks

### Acceptable Timeouts
| Scenario | Timeout | Tolerance |
|----------|---------|-----------|
| WiFi → Mobile | 5-10 sec | ±2 sec |
| Mobile → WiFi | 3-5 sec | ±2 sec |
| Disconnect → Reconnect | 10-15 sec | ±5 sec |
| Quality adjustment | 10-20 sec | ±5 sec |
| P2P reconnection | 5-10 sec | ±3 sec |

### Quality Thresholds
- **1080p**: ≥4.5 Mbps available bandwidth
- **720p**: ≥2.0 Mbps available bandwidth
- **480p**: ≥0.8 Mbps available bandwidth
- **360p**: <0.8 Mbps (fallback)

---

## Known Issues & Workarounds

### Issue 1: Slow WiFi Reconnection
**Symptom:** WiFi network redetected but takes 10+ seconds to reconnect

**Cause:** OS-level network interface initialization delay

**Workaround:** 
- Ensure WiFi reconnection is enabled (not forgotten networks)
- Temporarily disable mobile data for faster WiFi-only transition

### Issue 2: P2P ICE Candidate Timeout
**Symptom:** P2P connection takes 20+ seconds after network change

**Cause:** ICE candidate gathering from multiple sources

**Workaround:**
- Force ICE candidate refresh
- Check NAT traversal configuration
- May be normal for certain network topologies

### Issue 3: Quality Downgrade on Mobile
**Symptom:** Video quality drops sharply when switching to mobile

**Cause:** Mobile data has lower bandwidth than WiFi

**Workaround:**
- This is expected behavior
- Quality should upgrade when signal improves
- User can manually select lower quality in settings

---

## Test Report Template

```
═══════════════════════════════════════════════════════════
Mobility Management Test Report
═══════════════════════════════════════════════════════════

Date: _______________
Device: _______________
Tester: _______________
Duration: _______________

Test 1: WiFi to Mobile Switch
Result: ✅ PASS / ❌ FAIL
Notes: _______________________________
Logs: _______________________________

Test 2: Mobile to WiFi Switch
Result: ✅ PASS / ❌ FAIL
Notes: _______________________________
Logs: _______________________________

[... repeat for all tests ...]

Overall Status: ✅ PASS / ❌ FAIL
Issues Found:
1. _______________________________
2. _______________________________

Recommendations:
1. _______________________________
2. _______________________________

═══════════════════════════════════════════════════════════
```

---

## Next Steps

1. **Execute all tests** in the testing scenarios section
2. **Document results** using the test report template
3. **Fix any issues** found during testing
4. **Perform regression testing** on other features
5. **Load testing**: Test with 50+ simultaneous users
6. **Edge cases**: Unstable WiFi, high-latency networks

---

## Module Completion Status

After successful testing:
- [ ] All test scenarios pass
- [ ] No crashes on network transitions
- [ ] Quality adjusts appropriately
- [ ] P2P connections stable
- [ ] Chat/collaboration features work
- [ ] Session persistence maintained
- [ ] Performance within benchmarks

**Module 6.6 Status**: 🟢 READY FOR PRODUCTION (after testing)
