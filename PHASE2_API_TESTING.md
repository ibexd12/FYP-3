# Phase 2: Backend Service API Testing

## ✅ Backend Services Ready for Testing

All 6 module services have been implemented and registered in Program.cs:
- LoadBalancingService (Module 6.4)
- FlashCrowdMitigationService (Module 6.5)  
- OfflineDownloadManager (Module 6.8)
- CachingService (Module 6.9)
- CampusTrendAnalysisService (Module 6.11)
- PeerLogManager (Module 6.14)

## API Server Status

**Server**: Running at `http://192.167.0.105:5209`  
**Log Output**: 
```
[Modules] All service registrations complete (6.4, 6.5, 6.8, 6.9, 6.11, 6.14)
```

## Service Testing Endpoints

### 1. LoadBalancingService (Module 6.4)

**Purpose**: Round-robin peer selection with capacity weighting

**Test Cases**:

```bash
# Register a peer
curl -X POST "http://192.167.0.105:5209/api/loadbalancing/register" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","roomId":"room-123","bandwidth":5.5}'

# Get available peers
curl -X GET "http://192.167.0.105:5209/api/loadbalancing/peers?roomId=room-123"

# Select peer for chunk download
curl -X POST "http://192.167.0.105:5209/api/loadbalancing/select" \
  -H "Content-Type: application/json" \
  -d '{"roomId":"room-123","contentId":"video-001"}'

# Update peer capacity
curl -X PUT "http://192.167.0.105:5209/api/loadbalancing/update" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","bandwidth":7.2,"connectionCount":3}'

# Get stats
curl -X GET "http://192.167.0.105:5209/api/loadbalancing/stats?roomId=room-123"

# Remove peer
curl -X DELETE "http://192.167.0.105:5209/api/loadbalancing/peers/peer-1?roomId=room-123"
```

**Expected Outcomes**:
- ✅ Peer registers successfully
- ✅ Available peers list returns registered peers
- ✅ Peer selection uses capacity weighting
- ✅ Capacity updates reflect in stats
- ✅ Peer removal works

---

### 2. FlashCrowdMitigationService (Module 6.5)

**Purpose**: Detect traffic spikes and trigger mitigation

**Test Cases**:

```bash
# Start monitoring traffic
curl -X POST "http://192.167.0.105:5209/api/flashcrowd/monitor" \
  -H "Content-Type: application/json" \
  -d '{"roomId":"room-123"}'

# Record content popularity (simulate traffic spike)
curl -X POST "http://192.167.0.105:5209/api/flashcrowd/popularity" \
  -H "Content-Type: application/json" \
  -d '{"roomId":"room-123","contentId":"viral-video-001"}'

# Check if under attack
curl -X GET "http://192.167.0.105:5209/api/flashcrowd/check?roomId=room-123"

# Get status
curl -X GET "http://192.167.0.105:5209/api/flashcrowd/status?roomId=room-123"

# Get alternative peers (mitigation)
curl -X GET "http://192.167.0.105:5209/api/flashcrowd/alternatives?roomId=room-123"
```

**Expected Outcomes**:
- ✅ Monitoring starts without errors
- ✅ Popularity updates recorded
- ✅ Spike detection triggers on high request rate
- ✅ Status shows current attack state
- ✅ Alternative peers list for load distribution

---

### 3. OfflineDownloadManager (Module 6.8)

**Purpose**: Manage resumable offline video downloads

**Test Cases**:

```bash
# Start download
curl -X POST "http://192.167.0.105:5209/api/offlinedownload/start" \
  -H "Content-Type: application/json" \
  -d '{"videoId":"video-001","userId":"user-123","quality":"720p"}'

# Response: {"taskId":"task-abc123","status":"Queued"}

# Get progress
curl -X GET "http://192.167.0.105:5209/api/offlinedownload/progress?taskId=task-abc123"

# Pause download
curl -X POST "http://192.167.0.105:5209/api/offlinedownload/pause" \
  -H "Content-Type: application/json" \
  -d '{"taskId":"task-abc123"}'

# Resume download
curl -X POST "http://192.167.0.105:5209/api/offlinedownload/resume" \
  -H "Content-Type: application/json" \
  -d '{"taskId":"task-abc123"}'

# Get offline videos for user
curl -X GET "http://192.167.0.105:5209/api/offlinedownload/videos?userId=user-123"

# Check if can access
curl -X GET "http://192.167.0.105:5209/api/offlinedownload/access?videoId=video-001&userId=user-123"

# Delete offline video
curl -X DELETE "http://192.167.0.105:5209/api/offlinedownload/video/video-001?userId=user-123"

# Cancel download
curl -X POST "http://192.167.0.105:5209/api/offlinedownload/cancel" \
  -H "Content-Type: application/json" \
  -d '{"taskId":"task-abc123"}'
```

**Expected Outcomes**:
- ✅ Downloads start and return taskId
- ✅ Progress tracking works (0-100%)
- ✅ Pause/Resume functionality works
- ✅ License expiration checked (30 days)
- ✅ Download cancellation works

---

### 4. CachingService (Module 6.9)

**Purpose**: Dual-strategy caching (proactive + reactive)

**Test Cases**:

```bash
# Set cache (store video chunk)
curl -X POST "http://192.167.0.105:5209/api/caching/set" \
  -H "Content-Type: application/json" \
  -d '{"key":"chunk-001","contentType":"video/mp4","size":1024000}'

# Get from cache
curl -X GET "http://192.167.0.105:5209/api/caching/get?key=chunk-001"

# Check if exists
curl -X GET "http://192.167.0.105:5209/api/caching/exists?key=chunk-001"

# Remove from cache
curl -X DELETE "http://192.167.0.105:5209/api/caching/delete?key=chunk-001"

# Preload content (proactive strategy)
curl -X POST "http://192.167.0.105:5209/api/caching/preload" \
  -H "Content-Type: application/json" \
  -d '{"contentId":"video-001"}'

# Register room content
curl -X POST "http://192.167.0.105:5209/api/caching/register-room" \
  -H "Content-Type: application/json" \
  -d '{"roomId":"room-123","contentId":"video-001"}'

# Get room cached content
curl -X GET "http://192.167.0.105:5209/api/caching/room?roomId=room-123"

# Get cache stats
curl -X GET "http://192.167.0.105:5209/api/caching/stats"

# Clear expired cache
curl -X POST "http://192.167.0.105:5209/api/caching/cleanup"
```

**Expected Outcomes**:
- ✅ Cache operations complete (set/get/delete)
- ✅ Cache hit/miss tracking works
- ✅ 50GB limit enforced
- ✅ 48-hour TTL respected
- ✅ Cleanup removes expired entries
- ✅ Stats show cache metrics

---

### 5. CampusTrendAnalysisService (Module 6.11)

**Purpose**: Campus-based trending analysis and peer discovery

**Test Cases**:

```bash
# Record interaction
curl -X POST "http://192.167.0.105:5209/api/campustrend/interaction" \
  -H "Content-Type: application/json" \
  -d '{"contentId":"viral-001","peerId":"peer-1","campus":"Engineering"}'

# Get trending content (24-hour window)
curl -X GET "http://192.167.0.105:5209/api/campustrend/trending?campus=Engineering&limit=10"

# Get campus analytics
curl -X GET "http://192.167.0.105:5209/api/campustrend/analytics?campus=Engineering"

# Register peer location
curl -X POST "http://192.167.0.105:5209/api/campustrend/location" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","latitude":40.7128,"longitude":-74.0060,"campus":"Engineering"}'

# Find nearby peers (5km radius)
curl -X POST "http://192.167.0.105:5209/api/campustrend/nearby" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","latitude":40.7128,"longitude":-74.0060}'

# Get campus stats
curl -X GET "http://192.167.0.105:5209/api/campustrend/stats?campus=Engineering"
```

**Expected Outcomes**:
- ✅ Interactions recorded and aggregated
- ✅ Trending content ranked by interaction count
- ✅ 24-hour trending window enforced
- ✅ Nearby peers found within 5km radius
- ✅ Campus statistics calculated correctly

---

### 6. PeerLogManager (Module 6.14)

**Purpose**: Peer activity logging and reputation management

**Test Cases**:

```bash
# Log activity
curl -X POST "http://192.167.0.105:5209/api/peerlog/activity" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","activityType":"Upload","details":"Uploaded 50 chunks"}'

# Get peer activity logs
curl -X GET "http://192.167.0.105:5209/api/peerlog/logs?peerId=peer-1&days=7"

# Get reputation score
curl -X GET "http://192.167.0.105:5209/api/peerlog/reputation?peerId=peer-1"

# Update reputation (+5 for good behavior)
curl -X PUT "http://192.167.0.105:5209/api/peerlog/reputation" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","scoreChange":5}'

# Register content for peer
curl -X POST "http://192.167.0.105:5209/api/peerlog/content" \
  -H "Content-Type: application/json" \
  -d '{"peerId":"peer-1","contentId":"video-001"}'

# Get content providers
curl -X GET "http://192.167.0.105:5209/api/peerlog/providers?contentId=video-001"

# Remove content from peer
curl -X DELETE "http://192.167.0.105:5209/api/peerlog/content?peerId=peer-1&contentId=video-001"

# Get peer stats
curl -X GET "http://192.167.0.105:5209/api/peerlog/stats?peerId=peer-1"

# Clear old logs
curl -X POST "http://192.167.0.105:5209/api/peerlog/cleanup" \
  -H "Content-Type: application/json" \
  -d '{"daysToKeep":30}'
```

**Expected Outcomes**:
- ✅ Activities logged with timestamp
- ✅ Reputation scores tracked (0-100 scale)
- ✅ Content-to-peer mapping maintained
- ✅ Stats show peer metrics
- ✅ Old logs cleaned up automatically

---

## Testing Checklist

### LoadBalancingService
- [ ] Register peer with bandwidth
- [ ] Get available peers list
- [ ] Select peer for download
- [ ] Update peer capacity
- [ ] Get room stats
- [ ] Remove peer

### FlashCrowdMitigationService
- [ ] Start monitoring
- [ ] Detect traffic spike
- [ ] Get attack status
- [ ] Get alternative peers
- [ ] Verify 100% threshold detection

### OfflineDownloadManager
- [ ] Start download task
- [ ] Pause and resume
- [ ] Check download progress
- [ ] Verify 10GB storage limit
- [ ] Verify 30-day license expiration
- [ ] Delete offline video

### CachingService
- [ ] Set and retrieve cache
- [ ] Verify 50GB cache limit
- [ ] Verify 48-hour TTL
- [ ] Preload content (proactive)
- [ ] Register room content
- [ ] Check cache statistics

### CampusTrendAnalysisService
- [ ] Record user interactions
- [ ] Get trending content (24h window)
- [ ] Find nearby peers
- [ ] Get campus analytics
- [ ] Verify trend scoring

### PeerLogManager
- [ ] Log peer activities
- [ ] Track reputation changes
- [ ] Manage content mappings
- [ ] Get peer statistics
- [ ] Clean old logs

---

## Next Steps

1. ✅ **Phase 1**: Backend Service Registration (COMPLETE)
   - 6 services implemented and registered
   - Project builds with zero errors

2. 🔄 **Phase 2**: API Testing (IN PROGRESS)
   - Run all test cases above
   - Verify endpoint responses
   - Check error handling

3. ⏳ **Phase 3**: Frontend Integration
   - Integrate services into room controllers
   - Implement WebRTC/P2P enhancements
   - Add UI for offline downloads

4. ⏳ **Phase 4**: End-to-End Testing
   - Test P2P chunk transfer
   - Test fallback to server
   - Test network mobility

5. ⏳ **Phase 5**: Performance Optimization
   - Load testing
   - Bandwidth optimization
   - Cache efficiency

6. ⏳ **Phase 6**: Deployment Preparation
   - Production configuration
   - Monitoring setup
   - Documentation

7. ⏳ **Phase 7**: Go-Live
   - Canary deployment
   - User acceptance testing
   - Full rollout
