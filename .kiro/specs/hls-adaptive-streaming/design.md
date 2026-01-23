# Design Document: HLS Adaptive Bitrate Streaming

## Overview

This design implements HTTP Live Streaming (HLS) with adaptive bitrate technology for SwiftShare. The system will automatically transcode uploaded videos into multiple quality variants and serve them using HLS protocol, enabling smooth playback across varying network conditions. The video player will dynamically switch between quality levels based on available bandwidth, providing an optimal viewing experience.

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         Admin Upload                             │
│  ┌──────────────┐                                                │
│  │ Admin Panel  │──────► Upload Video (MP4, MOV, etc.)          │
│  └──────────────┘                                                │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Backend Processing                            │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  FileService                                             │   │
│  │  - Validate video                                        │   │
│  │  - Store original video                                  │   │
│  │  - Queue transcoding job                                 │   │
│  └────────────────┬─────────────────────────────────────────┘   │
│                   │                                              │
│                   ▼                                              │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  HLSTranscodingService (Background Queue)                │   │
│  │  - Process video with FFmpeg                             │   │
│  │  - Generate quality variants:                            │   │
│  │    • 1080p @ 5000 kbps                                   │   │
│  │    • 720p @ 2500 kbps                                    │   │
│  │    • 480p @ 1000 kbps                                    │   │
│  │    • 360p @ 600 kbps                                     │   │
│  │  - Create 6-second TS segments                           │   │
│  │  - Generate M3U8 playlists                               │   │
│  │  - Update database with HLS URLs                         │   │
│  └────────────────┬─────────────────────────────────────────┘   │
│                   │                                              │
│                   ▼                                              │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  File Storage Structure                                  │   │
│  │  /wwwroot/hls/{videoId}/                                 │   │
│  │    ├── master.m3u8 (master playlist)                     │   │
│  │    ├── 1080p/                                            │   │
│  │    │   ├── media.m3u8                                    │   │
│  │    │   └── segment_*.ts                                  │   │
│  │    ├── 720p/                                             │   │
│  │    ├── 480p/                                             │   │
│  │    └── 360p/                                             │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    HLS Streaming (HTTP)                          │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  Static File Serving                                     │   │
│  │  - Serve master.m3u8                                     │   │
│  │  - Serve media.m3u8 for each quality                     │   │
│  │  - Serve TS segments                                     │   │
│  │  - CORS headers enabled                                  │   │
│  │  - Cache-Control headers set                             │   │
│  └──────────────────────────────────────────────────────────┘   │
└────────────────────────────┬────────────────────────────────────┘
                             │
                             ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Flutter Mobile App                            │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  HLS Video Player                                        │   │
│  │  - Load master.m3u8                                      │   │
│  │  - Parse available qualities                             │   │
│  │  - Measure bandwidth                                     │   │
│  │  - Select optimal quality                                │   │
│  │  - Download segments                                     │   │
│  │  - Adaptive bitrate switching                            │   │
│  │  - Manual quality selection UI                           │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

### Component Interaction Flow

```
1. Admin uploads video
   ↓
2. FileService validates and stores original
   ↓
3. TranscodingJob queued in background
   ↓
4. HLSTranscodingService processes video
   ↓
5. FFmpeg generates multiple quality variants
   ↓
6. HLS files stored in organized structure
   ↓
7. Database updated with master playlist URL
   ↓
8. User joins room and requests video
   ↓
9. Flutter app loads master.m3u8
   ↓
10. Player measures bandwidth and selects quality
   ↓
11. Player downloads and plays TS segments
   ↓
12. Adaptive switching based on network conditions
```

## Components and Interfaces

### Backend Components

#### 1. HLSTranscodingService

**Purpose:** Transcode videos to HLS format with multiple quality variants

**Interface:**
```csharp
public interface IHLSTranscodingService
{
    Task<TranscodingResult> TranscodeToHLSAsync(string videoId, string inputPath, IProgress<int> progress);
    Task<List<QualityVariant>> GetAvailableQualitiesAsync(string videoId);
    Task<bool> IsTranscodingCompleteAsync(string videoId);
    Task<string> GetMasterPlaylistUrlAsync(string videoId);
    Task DeleteHLSFilesAsync(string videoId);
}

public class TranscodingResult
{
    public bool Success { get; set; }
    public string MasterPlaylistUrl { get; set; }
    public List<QualityVariant> Qualities { get; set; }
    public string ErrorMessage { get; set; }
    public long TotalSizeBytes { get; set; }
}

public class QualityVariant
{
    public string Resolution { get; set; } // "1080p", "720p", etc.
    public int Bitrate { get; set; } // kbps
    public string PlaylistUrl { get; set; }
    public long SizeBytes { get; set; }
}
```

**Key Methods:**
- `TranscodeToHLSAsync()` - Main transcoding method using FFmpeg
- `GenerateQualityVariant()` - Create single quality variant
- `CreateMasterPlaylist()` - Generate master M3U8 file
- `CreateMediaPlaylist()` - Generate media M3U8 for each quality
- `CleanupOnFailure()` - Remove partial files if transcoding fails

#### 2. TranscodingQueue

**Purpose:** Manage background transcoding jobs

**Interface:**
```csharp
public interface ITranscodingQueue
{
    Task EnqueueAsync(TranscodingJob job);
    Task<TranscodingJob> DequeueAsync();
    Task<List<TranscodingJob>> GetPendingJobsAsync();
    Task UpdateJobStatusAsync(string jobId, TranscodingStatus status, int progress);
    Task<TranscodingJob> GetJobByVideoIdAsync(string videoId);
}

public class TranscodingJob
{
    public string Id { get; set; }
    public string VideoId { get; set; }
    public string InputPath { get; set; }
    public TranscodingStatus Status { get; set; }
    public int Progress { get; set; }
    public DateTime QueuedAt { get; set; }
    public DateTime? StartedAt { get; set; }
    public DateTime? CompletedAt { get; set; }
    public string ErrorMessage { get; set; }
}

public enum TranscodingStatus
{
    Pending,
    InProgress,
    Completed,
    Failed
}
```

#### 3. HLSController

**Purpose:** API endpoints for HLS management

**Endpoints:**
```csharp
[ApiController]
[Route("api/[controller]")]
public class HLSController : ControllerBase
{
    // Get transcoding status
    [HttpGet("status/{videoId}")]
    public async Task<ActionResult<TranscodingStatusDto>> GetStatus(string videoId);
    
    // Get available qualities
    [HttpGet("qualities/{videoId}")]
    public async Task<ActionResult<List<QualityVariant>>> GetQualities(string videoId);
    
    // Trigger re-transcoding (admin only)
    [HttpPost("retranscode/{videoId}")]
    [Authorize(Roles = "Admin")]
    public async Task<ActionResult> RetranscodeVideo(string videoId);
    
    // Get master playlist URL
    [HttpGet("playlist/{videoId}")]
    public async Task<ActionResult<string>> GetMasterPlaylist(string videoId);
}
```

#### 4. Updated FileService

**Changes to existing FileService:**
```csharp
public async Task<FileUploadResult> UploadVideoAsync(IFormFile file, string userId)
{
    // Existing validation and storage logic...
    
    // NEW: Queue HLS transcoding
    var transcodingJob = new TranscodingJob
    {
        Id = Guid.NewGuid().ToString(),
        VideoId = fileEntity.Id,
        InputPath = filePath,
        Status = TranscodingStatus.Pending,
        QueuedAt = DateTime.UtcNow
    };
    
    await _transcodingQueue.EnqueueAsync(transcodingJob);
    
    return result;
}
```

### Frontend Components

#### 1. HLSVideoPlayer Widget

**Purpose:** Flutter widget for HLS video playback with adaptive bitrate

**Implementation:**
```dart
class HLSVideoPlayer extends StatefulWidget {
  final String masterPlaylistUrl;
  final bool enableAdaptiveBitrate;
  final String? preferredQuality;
  
  const HLSVideoPlayer({
    required this.masterPlaylistUrl,
    this.enableAdaptiveBitrate = true,
    this.preferredQuality,
  });
}

class _HLSVideoPlayerState extends State<HLSVideoPlayer> {
  late VideoPlayerController _controller;
  List<QualityOption> _availableQualities = [];
  String? _currentQuality;
  bool _isAdaptive = true;
  
  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }
  
  Future<void> _initializePlayer() async {
    // Load master playlist
    // Parse available qualities
    // Initialize video controller with HLS URL
    // Set up bandwidth monitoring
    // Enable adaptive bitrate if configured
  }
  
  void _switchQuality(String quality) {
    // Switch to specific quality variant
    // Maintain current playback position
  }
  
  void _enableAdaptiveBitrate() {
    // Enable automatic quality switching
  }
}
```

#### 2. QualitySelector Widget

**Purpose:** UI for manual quality selection

```dart
class QualitySelector extends StatelessWidget {
  final List<QualityOption> qualities;
  final String? currentQuality;
  final bool isAdaptive;
  final Function(String?) onQualitySelected;
  
  @override
  Widget build(BuildContext context) {
    return BottomSheet(
      child: Column(
        children: [
          // "Auto" option
          ListTile(
            title: Text('Auto (Adaptive)'),
            trailing: isAdaptive ? Icon(Icons.check) : null,
            onTap: () => onQualitySelected(null),
          ),
          // Quality options
          ...qualities.map((q) => ListTile(
            title: Text(q.resolution),
            subtitle: Text('${q.bitrate} kbps'),
            trailing: currentQuality == q.resolution ? Icon(Icons.check) : null,
            onTap: () => onQualitySelected(q.resolution),
          )),
        ],
      ),
    );
  }
}
```

#### 3. BandwidthMonitor

**Purpose:** Measure network speed for adaptive bitrate

```dart
class BandwidthMonitor {
  final List<double> _recentSpeeds = [];
  final int _sampleSize = 5;
  
  void recordSegmentDownload(int bytes, Duration duration) {
    final speedMbps = (bytes * 8) / duration.inMicroseconds;
    _recentSpeeds.add(speedMbps);
    if (_recentSpeeds.length > _sampleSize) {
      _recentSpeeds.removeAt(0);
    }
  }
  
  double getAverageBandwidth() {
    if (_recentSpeeds.isEmpty) return 0;
    return _recentSpeeds.reduce((a, b) => a + b) / _recentSpeeds.length;
  }
  
  String recommendQuality() {
    final bandwidth = getAverageBandwidth();
    if (bandwidth >= 5.0) return '1080p';
    if (bandwidth >= 2.5) return '720p';
    if (bandwidth >= 1.0) return '480p';
    return '360p';
  }
}
```

## Data Models

### Database Schema Updates

#### Files Collection (Updated)

```csharp
public class Files
{
    // Existing fields...
    public string Id { get; set; }
    public string UserId { get; set; }
    public string FileName { get; set; }
    public string FileUrl { get; set; }
    
    // NEW HLS fields
    public bool IsHLSEnabled { get; set; }
    public string? HLSMasterPlaylistUrl { get; set; }
    public List<HLSQualityVariant>? HLSQualities { get; set; }
    public TranscodingStatus TranscodingStatus { get; set; }
    public int TranscodingProgress { get; set; }
    public DateTime? TranscodingCompletedAt { get; set; }
    public long HLSTotalSizeBytes { get; set; }
}

public class HLSQualityVariant
{
    public string Resolution { get; set; }
    public int Bitrate { get; set; }
    public string PlaylistUrl { get; set; }
    public long SizeBytes { get; set; }
}
```

#### New TranscodingJobs Collection

```csharp
public class TranscodingJob
{
    public string Id { get; set; }
    public string VideoId { get; set; }
    public string InputPath { get; set; }
    public TranscodingStatus Status { get; set; }
    public int Progress { get; set; }
    public DateTime QueuedAt { get; set; }
    public DateTime? StartedAt { get; set; }
    public DateTime? CompletedAt { get; set; }
    public string? ErrorMessage { get; set; }
    public int RetryCount { get; set; }
}
```

### Frontend Models

```dart
class HLSVideoInfo {
  final String videoId;
  final String masterPlaylistUrl;
  final List<QualityOption> availableQualities;
  final TranscodingStatus transcodingStatus;
  final int transcodingProgress;
  
  HLSVideoInfo({
    required this.videoId,
    required this.masterPlaylistUrl,
    required this.availableQualities,
    required this.transcodingStatus,
    required this.transcodingProgress,
  });
}

class QualityOption {
  final String resolution;
  final int bitrate;
  final String playlistUrl;
  
  QualityOption({
    required this.resolution,
    required this.bitrate,
    required this.playlistUrl,
  });
}

enum TranscodingStatus {
  pending,
  inProgress,
  completed,
  failed,
}
```

## FFmpeg Commands

### Master Transcoding Command

```bash
# Generate all quality variants in parallel
ffmpeg -i input.mp4 \
  -filter_complex \
  "[0:v]split=4[v1][v2][v3][v4]; \
   [v1]scale=w=1920:h=1080[v1out]; \
   [v2]scale=w=1280:h=720[v2out]; \
   [v3]scale=w=854:h=480[v3out]; \
   [v4]scale=w=640:h=360[v4out]" \
  -map "[v1out]" -c:v:0 libx264 -b:v:0 5000k -maxrate:v:0 5350k -bufsize:v:0 7500k \
  -map "[v2out]" -c:v:1 libx264 -b:v:1 2500k -maxrate:v:1 2675k -bufsize:v:1 3750k \
  -map "[v3out]" -c:v:2 libx264 -b:v:2 1000k -maxrate:v:2 1070k -bufsize:v:2 1500k \
  -map "[v4out]" -c:v:3 libx264 -b:v:3 600k -maxrate:v:3 642k -bufsize:v:3 900k \
  -map 0:a -c:a aac -b:a 128k -ac 2 \
  -f hls \
  -hls_time 6 \
  -hls_playlist_type vod \
  -hls_segment_filename "hls/%v/segment_%03d.ts" \
  -master_pl_name master.m3u8 \
  -var_stream_map "v:0,a:0 v:1,a:0 v:2,a:0 v:3,a:0" \
  hls/%v/media.m3u8
```

### Individual Quality Command (Fallback)

```bash
# Generate single quality variant
ffmpeg -i input.mp4 \
  -vf scale=w=1280:h=720 \
  -c:v libx264 -b:v 2500k -maxrate 2675k -bufsize 3750k \
  -c:a aac -b:a 128k -ac 2 \
  -f hls \
  -hls_time 6 \
  -hls_playlist_type vod \
  -hls_segment_filename "hls/720p/segment_%03d.ts" \
  hls/720p/media.m3u8
```

## File Structure

### HLS Output Directory Structure

```
wwwroot/
└── hls/
    └── {videoId}/
        ├── master.m3u8              # Master playlist
        ├── 1080p/
        │   ├── media.m3u8           # 1080p media playlist
        │   ├── segment_000.ts
        │   ├── segment_001.ts
        │   └── ...
        ├── 720p/
        │   ├── media.m3u8
        │   ├── segment_000.ts
        │   └── ...
        ├── 480p/
        │   ├── media.m3u8
        │   ├── segment_000.ts
        │   └── ...
        └── 360p/
            ├── media.m3u8
            ├── segment_000.ts
            └── ...
```

### Master Playlist Example (master.m3u8)

```m3u8
#EXTM3U
#EXT-X-VERSION:3

#EXT-X-STREAM-INF:BANDWIDTH=5000000,RESOLUTION=1920x1080
1080p/media.m3u8

#EXT-X-STREAM-INF:BANDWIDTH=2500000,RESOLUTION=1280x720
720p/media.m3u8

#EXT-X-STREAM-INF:BANDWIDTH=1000000,RESOLUTION=854x480
480p/media.m3u8

#EXT-X-STREAM-INF:BANDWIDTH=600000,RESOLUTION=640x360
360p/media.m3u8
```

### Media Playlist Example (720p/media.m3u8)

```m3u8
#EXTM3U
#EXT-X-VERSION:3
#EXT-X-TARGETDURATION:6
#EXT-X-MEDIA-SEQUENCE:0
#EXT-X-PLAYLIST-TYPE:VOD

#EXTINF:6.000000,
segment_000.ts
#EXTINF:6.000000,
segment_001.ts
#EXTINF:6.000000,
segment_002.ts
#EXTINF:4.500000,
segment_003.ts

#EXT-X-ENDLIST
```

## Error Handling

### Transcoding Errors

1. **Invalid Input Format**
   - Validate video format before queuing
   - Return clear error message to admin
   - Do not queue transcoding job

2. **FFmpeg Failure**
   - Log detailed error from FFmpeg
   - Retry up to 3 times with exponential backoff
   - Mark job as failed after retries exhausted
   - Notify admin via dashboard

3. **Disk Space Insufficient**
   - Check available space before transcoding
   - Fail gracefully with clear message
   - Clean up partial files

4. **Partial Transcoding**
   - If some qualities succeed but others fail
   - Keep successful qualities
   - Mark job as partially completed
   - Allow manual retry for failed qualities

### Playback Errors

1. **Playlist Not Found**
   - Check if transcoding is complete
   - Fall back to original video if HLS unavailable
   - Display message: "Video is being processed"

2. **Segment Download Failure**
   - Retry segment download up to 3 times
   - Skip segment if all retries fail
   - Continue playback with next segment

3. **Quality Switch Failure**
   - Revert to previous quality
   - Disable adaptive bitrate temporarily
   - Log error for debugging

4. **Network Timeout**
   - Pause playback
   - Show buffering indicator
   - Resume when network recovers

## Testing Strategy

### Unit Tests

1. **HLSTranscodingService Tests**
   - Test FFmpeg command generation
   - Test playlist creation
   - Test error handling
   - Test cleanup on failure

2. **TranscodingQueue Tests**
   - Test job enqueueing
   - Test job dequeueing (FIFO)
   - Test status updates
   - Test concurrent access

3. **BandwidthMonitor Tests**
   - Test speed calculation
   - Test quality recommendation
   - Test sample averaging

### Integration Tests

1. **End-to-End Transcoding**
   - Upload video
   - Verify transcoding completes
   - Verify all quality variants created
   - Verify playlists are valid

2. **HLS Playback**
   - Load master playlist
   - Parse available qualities
   - Download and play segments
   - Verify adaptive switching

3. **Room Synchronization**
   - Create room with HLS video
   - Join as member
   - Verify sync works across qualities
   - Test quality switching during sync

### Performance Tests

1. **Transcoding Performance**
   - Measure time to transcode various video lengths
   - Test concurrent transcoding jobs
   - Monitor CPU and memory usage

2. **Streaming Performance**
   - Test concurrent HLS streams
   - Measure segment delivery latency
   - Test bandwidth under load

## Security Considerations

1. **File Access Control**
   - Validate user permissions before serving HLS files
   - Use secure file paths (prevent directory traversal)
   - Set appropriate file permissions

2. **CORS Configuration**
   - Allow only trusted origins
   - Set appropriate CORS headers

3. **Rate Limiting**
   - Limit transcoding requests per user
   - Limit segment download rate to prevent abuse

4. **Input Validation**
   - Validate video file format
   - Check file size limits
   - Sanitize file names

## Performance Optimization

1. **Transcoding Optimization**
   - Use hardware acceleration (NVENC, Quick Sync)
   - Process multiple qualities in parallel
   - Use optimal FFmpeg presets (fast, medium)

2. **Caching Strategy**
   - Cache master playlists (5 minutes)
   - Cache media playlists (1 hour)
   - Cache segments (24 hours)
   - Use CDN for segment delivery (future)

3. **Database Optimization**
   - Index videoId in TranscodingJobs
   - Index status in TranscodingJobs
   - Cache transcoding status in memory

4. **Network Optimization**
   - Use HTTP/2 for multiplexing
   - Enable gzip compression for playlists
   - Use range requests for segments

## Deployment Considerations

1. **Storage Requirements**
   - Estimate 3-4x original video size for all HLS variants
   - Plan for storage growth
   - Implement storage monitoring

2. **Processing Power**
   - Transcoding is CPU-intensive
   - Consider dedicated transcoding server
   - Use background workers

3. **Bandwidth**
   - HLS increases bandwidth usage (multiple qualities)
   - Monitor bandwidth consumption
   - Consider CDN for scaling

4. **Monitoring**
   - Track transcoding queue length
   - Monitor transcoding success/failure rate
   - Alert on disk space issues
   - Track HLS playback errors

---

## Summary

This design provides a comprehensive HLS adaptive bitrate streaming solution that:
- Automatically transcodes videos to multiple quality variants
- Serves videos using industry-standard HLS protocol
- Enables adaptive bitrate switching for smooth playback
- Provides manual quality selection for user control
- Maintains room synchronization across quality variants
- Handles errors gracefully with fallback mechanisms
- Optimizes performance for concurrent users
- Integrates seamlessly with existing SwiftShare architecture

The implementation will significantly improve video streaming quality and user experience across varying network conditions.
