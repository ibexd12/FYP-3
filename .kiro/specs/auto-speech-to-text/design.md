# Auto Speech-to-Text Subtitle Generation - Design Document

## Overview

This design document outlines the architecture and implementation approach for automatic subtitle generation using Vosk speech recognition. The system will extract audio from videos, process it through Vosk's offline speech recognition engine, generate SRT-formatted subtitles, cache them for reuse, and display them synchronized with video playback.

The solution is completely free, works offline after initial setup, and integrates seamlessly with the existing manual subtitle upload system.

## Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     Flutter Application                          │
├─────────────────────────────────────────────────────────────────┤
│                                                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │              Room Detail Screen (UI Layer)                  │ │
│  │  - Video Player (Chewie)                                   │ │
│  │  - Subtitle Button & Selector Dialog                       │ │
│  │  - Subtitle Display (SubtitleWrapper)                      │ │
│  │  - Progress Indicators                                     │ │
│  └──────────────────┬─────────────────────────────────────────┘ │
│                     │                                             │
│                     ▼                                             │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │           Subtitle Generation Orchestrator                  │ │
│  │  - Coordinates all subtitle generation steps               │ │
│  │  - Manages state (generating, loading, error)              │ │
│  │  - Handles caching logic                                   │ │
│  └──────┬──────────────┬──────────────┬──────────────────────┘ │
│         │              │              │                          │
│         ▼              ▼              ▼                          │
│  ┌──────────┐  ┌──────────────┐  ┌─────────────────┐          │
│  │  Cache   │  │    Audio     │  │  Speech-to-Text │          │
│  │ Service  │  │  Extractor   │  │    Service      │          │
│  │          │  │   Service    │  │    (Vosk)       │          │
│  └──────────┘  └──────────────┘  └─────────────────┘          │
│       │              │                     │                     │
│       ▼              ▼                     ▼                     │
│  ┌──────────┐  ┌──────────────┐  ┌─────────────────┐          │
│  │  Local   │  │   FFmpeg     │  │  Vosk Model     │          │
│  │ Storage  │  │   Library    │  │  (40MB)         │          │
│  └──────────┘  └──────────────┘  └─────────────────┘          │
│                                                                   │
└─────────────────────────────────────────────────────────────────┘
```

### Component Interaction Flow

```
User Action: Enable Auto-Generated Subtitles
    │
    ▼
┌─────────────────────────────────────────┐
│ 1. Check if Vosk model is downloaded    │
│    - If NO: Download model (40MB)       │
│    - If YES: Proceed                    │
└────────────┬────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────┐
│ 2. Check subtitle cache                 │
│    - Key: {videoId}_en_auto.srt         │
└────────────┬────────────────────────────┘
             │
             ├─── Cache HIT ───┐
             │                  │
             │                  ▼
             │         ┌─────────────────────┐
             │         │ Load from cache     │
             │         │ Display subtitles   │
             │         └─────────────────────┘
             │
             └─── Cache MISS ──┐
                                │
                                ▼
                    ┌─────────────────────────┐
                    │ 3. Extract audio stream │
                    │    - Chunk size: 1-2s   │
                    └────────┬────────────────┘
                             │
                             ▼
                    ┌─────────────────────────┐
                    │ 4. Process with Vosk    │
                    │    - Real-time STT      │
                    │    - Generate timestamps│
                    └────────┬────────────────┘
                             │
                             ▼
                    ┌─────────────────────────┐
                    │ 5. Format as SRT        │
                    │    - Add sequence nums  │
                    │    - Format timestamps  │
                    └────────┬────────────────┘
                             │
                             ▼
                    ┌─────────────────────────┐
                    │ 6. Save to cache        │
                    │ 7. Display subtitles    │
                    └─────────────────────────┘
```

## Components and Interfaces

### 1. Speech-to-Text Service

**Responsibility**: Manages Vosk speech recognition engine and converts audio to text.

**Interface**:
```dart
class SpeechToTextService {
  // Initialize Vosk with model
  Future<void> initialize(String modelPath);
  
  // Check if service is ready
  bool get isInitialized;
  
  // Process audio chunk and return transcription
  Future<TranscriptionResult> processAudioChunk(
    Uint8List audioData,
    Duration timestamp,
  );
  
  // Process entire audio file
  Stream<SubtitleSegment> processAudioFile(String audioPath);
  
  // Clean up resources
  Future<void> dispose();
}

class TranscriptionResult {
  final String text;
  final double confidence;
  final Duration startTime;
  final Duration endTime;
}

class SubtitleSegment {
  final int index;
  final Duration startTime;
  final Duration endTime;
  final String text;
  
  String toSrtFormat();
}
```

**Dependencies**:
- `vosk_flutter` package for speech recognition
- Vosk English model file (40MB)

### 2. Audio Extractor Service

**Responsibility**: Extracts audio stream from video files and provides audio chunks for processing.

**Interface**:
```dart
class AudioExtractorService {
  // Extract audio from video URL/path
  Future<String> extractAudioFile(String videoPath);
  
  // Stream audio in chunks for real-time processing
  Stream<AudioChunk> streamAudioChunks(
    String videoPath,
    {Duration chunkDuration = const Duration(seconds: 2)}
  );
  
  // Get audio at specific timestamp
  Future<AudioChunk> getAudioAtTimestamp(
    String videoPath,
    Duration timestamp,
    Duration duration,
  );
}

class AudioChunk {
  final Uint8List data;
  final Duration timestamp;
  final Duration duration;
  final int sampleRate;
}
```

**Dependencies**:
- `ffmpeg_kit_flutter` for audio extraction
- `path_provider` for temporary file storage

### 3. Subtitle Cache Service

**Responsibility**: Manages local storage of generated subtitles for quick retrieval.

**Interface**:
```dart
class SubtitleCacheService {
  // Save generated subtitle to cache
  Future<void> saveSubtitle(
    String videoId,
    String language,
    String srtContent,
  );
  
  // Load subtitle from cache
  Future<String?> loadSubtitle(String videoId, String language);
  
  // Check if subtitle exists in cache
  Future<bool> hasSubtitle(String videoId, String language);
  
  // Delete subtitle from cache
  Future<void> deleteSubtitle(String videoId, String language);
  
  // Clear all cached subtitles
  Future<void> clearCache();
  
  // Get cache size
  Future<int> getCacheSize();
  
  // Manage cache size (delete old entries if > 100MB)
  Future<void> manageCacheSize();
}
```

**Dependencies**:
- `path_provider` for app directory
- `dart:io` for file operations

### 4. Vosk Model Manager

**Responsibility**: Downloads, stores, and manages the Vosk speech recognition model.

**Interface**:
```dart
class VoskModelManager {
  // Check if model is downloaded
  Future<bool> isModelDownloaded();
  
  // Download model with progress
  Stream<DownloadProgress> downloadModel();
  
  // Get model file path
  Future<String> getModelPath();
  
  // Delete model
  Future<void> deleteModel();
  
  // Get model size
  Future<int> getModelSize();
}

class DownloadProgress {
  final int bytesDownloaded;
  final int totalBytes;
  final double percentage;
  final Duration estimatedTimeRemaining;
}
```

**Dependencies**:
- `http` or `dio` for downloading
- `path_provider` for storage location

### 5. Subtitle Generation Orchestrator

**Responsibility**: Coordinates the entire subtitle generation process and manages state.

**Interface**:
```dart
class SubtitleGenerationOrchestrator {
  // Generate subtitles for a video
  Stream<GenerationState> generateSubtitles(String videoId, String videoUrl);
  
  // Cancel ongoing generation
  Future<void> cancelGeneration();
  
  // Get generation progress
  GenerationState get currentState;
}

enum GenerationStatus {
  idle,
  checkingCache,
  downloadingModel,
  extractingAudio,
  processing,
  completed,
  error,
}

class GenerationState {
  final GenerationStatus status;
  final double progress; // 0.0 to 1.0
  final String? message;
  final String? errorMessage;
  final String? srtContent;
}
```

## Data Models

### Generated Subtitle Model

```dart
class GeneratedSubtitle {
  final String id;
  final String videoId;
  final String language;
  final String srtContent;
  final DateTime generatedAt;
  final int fileSize;
  final SubtitleSource source;
  
  GeneratedSubtitle({
    required this.id,
    required this.videoId,
    required this.language,
    required this.srtContent,
    required this.generatedAt,
    required this.fileSize,
    required this.source,
  });
  
  Map<String, dynamic> toJson();
  factory GeneratedSubtitle.fromJson(Map<String, dynamic> json);
}

enum SubtitleSource {
  manual,      // Uploaded by admin
  autoGenerated, // Generated by Vosk
}
```

### SRT Subtitle Format

```dart
class SrtSubtitle {
  final List<SrtEntry> entries;
  
  SrtSubtitle(this.entries);
  
  // Parse SRT string to object
  factory SrtSubtitle.parse(String srtContent);
  
  // Convert to SRT string
  String toSrtString();
  
  // Get subtitle text at specific timestamp
  String? getTextAtTime(Duration timestamp);
}

class SrtEntry {
  final int index;
  final Duration startTime;
  final Duration endTime;
  final String text;
  
  SrtEntry({
    required this.index,
    required this.startTime,
    required this.endTime,
    required this.text,
  });
  
  // Format: "00:00:05,000 --> 00:00:07,500"
  String formatTimestamp();
  
  // Format complete SRT entry
  String toSrtFormat();
}
```

### Cache Metadata

```dart
class CacheMetadata {
  final String videoId;
  final String language;
  final DateTime cachedAt;
  final int fileSize;
  final String filePath;
  
  CacheMetadata({
    required this.videoId,
    required this.language,
    required this.cachedAt,
    required this.fileSize,
    required this.filePath,
  });
  
  Map<String, dynamic> toJson();
  factory CacheMetadata.fromJson(Map<String, dynamic> json);
}
```

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: Subtitle synchronization accuracy
*For any* video playback position and generated subtitle, when the video is at timestamp T, the displayed subtitle text should match the SRT entry where T is between startTime and endTime with tolerance of 500ms.
**Validates: Requirements 2.2**

### Property 2: Cache hit consistency
*For any* video that has been processed before, requesting auto-generated subtitles should load from cache and return identical SRT content to the originally generated version.
**Validates: Requirements 4.2, 4.3**

### Property 3: SRT format validity
*For any* generated subtitle file, the content should be valid SRT format with sequential indices, properly formatted timestamps (HH:MM:SS,mmm), and non-empty text for each entry.
**Validates: Requirements 4.4**

### Property 4: Audio chunk processing completeness
*For any* video of duration D, the audio extraction should produce chunks that cover the entire duration from 0 to D without gaps or overlaps exceeding 100ms.
**Validates: Requirements 5.1**

### Property 5: Model download idempotence
*For any* device, downloading the Vosk model multiple times should result in the same model file being stored, and subsequent subtitle generations should produce consistent results.
**Validates: Requirements 9.3**

### Property 6: Resource cleanup
*For any* subtitle generation session, when generation is cancelled or completed, all temporary audio files and processing resources should be released within 5 seconds.
**Validates: Requirements 5.5**

### Property 7: Progress monotonicity
*For any* subtitle generation process, the progress percentage should never decrease and should reach 100% when generation completes successfully.
**Validates: Requirements 6.2**

### Property 8: Confidence threshold filtering
*For any* transcription result with confidence below 50%, that text segment should not appear in the final SRT subtitle file.
**Validates: Requirements 7.5**

### Property 9: Cache size management
*For any* cache state, when total cache size exceeds 100MB, the oldest cached subtitles should be deleted until size is below 100MB.
**Validates: Requirements 4.5**

### Property 10: Subtitle source distinction
*For any* video with both manual and auto-generated subtitles, the subtitle selector should display both options with distinct labels, and selecting each should load the correct subtitle content.
**Validates: Requirements 8.1, 8.2, 8.3**

## Error Handling

### Error Categories

#### 1. Model Download Errors
- **Network failure**: Retry with exponential backoff (3 attempts)
- **Insufficient storage**: Show error, prompt user to free space
- **Corrupted download**: Delete partial file, retry download

#### 2. Audio Extraction Errors
- **Video file not accessible**: Show error "Cannot access video file"
- **Unsupported format**: Show error "Video format not supported"
- **FFmpeg failure**: Log error, show "Audio extraction failed"

#### 3. Speech Recognition Errors
- **Model not loaded**: Download model first
- **Audio format incompatible**: Convert audio format
- **Processing timeout**: Cancel and show error

#### 4. Cache Errors
- **Storage full**: Clear old cache entries automatically
- **File corruption**: Delete corrupted cache, regenerate
- **Permission denied**: Request storage permissions

#### 5. Synchronization Errors
- **Timestamp mismatch**: Recalculate timestamps
- **Missing subtitle at position**: Show no subtitle (graceful degradation)

### Error Recovery Strategies

```dart
class ErrorRecoveryStrategy {
  // Retry with exponential backoff
  Future<T> retryWithBackoff<T>(
    Future<T> Function() operation,
    {int maxAttempts = 3}
  );
  
  // Fallback to cached version
  Future<String?> fallbackToCache(String videoId);
  
  // Graceful degradation (continue without subtitles)
  void degradeGracefully(String errorMessage);
  
  // Clear and retry
  Future<void> clearAndRetry(String videoId);
}
```

## Testing Strategy

### Unit Testing

**Test Coverage Areas**:
1. **SRT Parsing and Formatting**
   - Parse valid SRT content
   - Handle malformed SRT
   - Format timestamps correctly
   - Generate sequential indices

2. **Cache Operations**
   - Save and load subtitles
   - Handle cache misses
   - Manage cache size limits
   - Delete old entries

3. **Audio Chunk Processing**
   - Split audio into correct chunk sizes
   - Handle edge cases (very short/long videos)
   - Timestamp calculation accuracy

4. **Model Management**
   - Check model existence
   - Handle download progress
   - Verify model integrity

**Testing Framework**: Flutter's built-in `test` package

### Property-Based Testing

**Property Testing Framework**: `check` package for Dart

**Properties to Test**:

1. **Property 1: Subtitle synchronization accuracy**
   - Generate random video timestamps
   - Verify subtitle lookup returns correct entry
   - **Feature: auto-speech-to-text, Property 1: Subtitle synchronization accuracy**

2. **Property 2: Cache hit consistency**
   - Generate random subtitle content
   - Save to cache, load multiple times
   - Verify content is identical
   - **Feature: auto-speech-to-text, Property 2: Cache hit consistency**

3. **Property 3: SRT format validity**
   - Generate random subtitle segments
   - Convert to SRT format
   - Parse back and verify structure
   - **Feature: auto-speech-to-text, Property 3: SRT format validity**

4. **Property 4: Audio chunk processing completeness**
   - Generate random video durations
   - Extract chunks
   - Verify total coverage equals duration
   - **Feature: auto-speech-to-text, Property 4: Audio chunk processing completeness**

5. **Property 9: Cache size management**
   - Generate random cache entries
   - Fill cache beyond 100MB
   - Verify oldest entries are deleted
   - **Feature: auto-speech-to-text, Property 9: Cache size management**

**Configuration**: Each property test should run minimum 100 iterations.

### Integration Testing

1. **End-to-End Subtitle Generation**
   - Test complete flow from video to displayed subtitles
   - Verify UI updates correctly
   - Test with sample videos

2. **Cache Integration**
   - Test first-time generation vs cached load
   - Verify performance difference

3. **Error Scenarios**
   - Test network failures during model download
   - Test insufficient storage
   - Test corrupted cache files

### Manual Testing Checklist

- [ ] Enable subtitles on a new video (first time)
- [ ] Enable subtitles on same video (cached)
- [ ] Test with clear speech video
- [ ] Test with background noise
- [ ] Test with music-only video
- [ ] Test pause/resume during generation
- [ ] Test switching between manual and auto subtitles
- [ ] Test on low-end device (performance)
- [ ] Test with poor network (model download)
- [ ] Test cache size management (fill cache)

## Performance Considerations

### Memory Usage

**Target**: < 50MB additional memory during subtitle generation

**Optimization Strategies**:
- Process audio in small chunks (1-2 seconds)
- Release processed chunks immediately
- Use streaming instead of loading entire audio file
- Limit Vosk model size (use small model: 40MB)

### CPU Usage

**Target**: < 15% additional CPU during generation

**Optimization Strategies**:
- Run speech recognition on background isolate
- Throttle processing to match playback speed
- Pause processing when video is paused
- Use efficient audio format (16kHz, mono)

### Battery Impact

**Mitigation**:
- Only process when subtitles are enabled
- Stop processing immediately when disabled
- Use hardware acceleration where available
- Cache results to avoid reprocessing

### Storage Management

**Cache Size Limit**: 100MB

**Management Strategy**:
```dart
// LRU (Least Recently Used) cache eviction
class CacheEvictionPolicy {
  Future<void> enforceLimit() async {
    final cacheSize = await getCacheSize();
    if (cacheSize > 100 * 1024 * 1024) { // 100MB
      final entries = await getCacheEntries();
      entries.sort((a, b) => a.lastAccessed.compareTo(b.lastAccessed));
      
      // Delete oldest until under limit
      for (final entry in entries) {
        await deleteEntry(entry);
        if (await getCacheSize() < 100 * 1024 * 1024) break;
      }
    }
  }
}
```

### Network Usage

**Model Download**: 40MB (one-time)

**Optimization**:
- Download only on WiFi by default
- Show download size before starting
- Allow user to cancel download
- Resume interrupted downloads

## UI/UX Design

### Subtitle Selector Dialog (Enhanced)

```
┌─────────────────────────────────────────┐
│  Select Subtitle Language                │
├─────────────────────────────────────────┤
│  ○ None                                  │
│                                          │
│  Manual Subtitles:                       │
│  ○ English (Manual)                      │
│  ○ Hindi (Manual)                        │
│                                          │
│  Auto-Generated:                         │
│  ● English (Auto-generated) 🤖           │
│                                          │
│  ⓘ Auto-generated subtitles may         │
│     contain errors                       │
│                                          │
│  [Cancel]              [Apply]           │
└─────────────────────────────────────────┘
```

### Model Download Dialog

```
┌─────────────────────────────────────────┐
│  Download Speech Recognition Model       │
├─────────────────────────────────────────┤
│  To enable auto-generated subtitles,     │
│  download the English model (40MB)       │
│                                          │
│  ⚠ Use WiFi to avoid data charges       │
│                                          │
│  Downloading...                          │
│  ████████████░░░░░░░░ 65%               │
│  26MB / 40MB                             │
│  Estimated: 15 seconds                   │
│                                          │
│  [Cancel]                                │
└─────────────────────────────────────────┘
```

### Generation Progress Indicator

```
┌─────────────────────────────────────────┐
│  🎤 Generating subtitles...              │
│  ████████████████░░░░ 78%               │
│  Processing audio...                     │
└─────────────────────────────────────────┘
```

### Success Message

```
┌─────────────────────────────────────────┐
│  ✓ Subtitles ready                       │
└─────────────────────────────────────────┘
```

### Error Message

```
┌─────────────────────────────────────────┐
│  ✗ Failed to generate subtitles          │
│  Error: Cannot extract audio             │
│  [Retry]  [Cancel]                       │
└─────────────────────────────────────────┘
```

## Security Considerations

### Privacy

- **No data transmission**: All processing happens locally
- **No cloud services**: Vosk runs entirely offline
- **No telemetry**: No usage data sent to external servers

### Storage Security

- **Cache location**: App-private directory (not accessible to other apps)
- **No sensitive data**: Subtitles are not considered sensitive
- **User control**: Users can clear cache anytime

### Model Integrity

- **Checksum verification**: Verify model file integrity after download
- **Trusted source**: Download model from official Vosk repository
- **Version pinning**: Use specific model version to ensure consistency

## Deployment Considerations

### Dependencies to Add

```yaml
# pubspec.yaml
dependencies:
  vosk_flutter: ^0.3.0
  ffmpeg_kit_flutter: ^5.1.0
  path_provider: ^2.1.0
  http: ^1.1.0
```

### Platform-Specific Configuration

#### Android
```xml
<!-- android/app/src/main/AndroidManifest.xml -->
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
```

#### iOS
```xml
<!-- ios/Runner/Info.plist -->
<key>NSMicrophoneUsageDescription</key>
<string>Required for audio processing</string>
```

### Build Configuration

- **Minimum SDK**: Android 21+, iOS 12+
- **Model bundling**: Option to bundle model with app (increases APK size by 40MB)
- **Download on demand**: Recommended approach (smaller APK)

## Future Enhancements

### Phase 2 Features

1. **Multi-language support**: Add models for Spanish, Hindi, Arabic, etc.
2. **Speaker diarization**: Identify different speakers
3. **Punctuation improvement**: Better sentence formatting
4. **Custom vocabulary**: Allow users to add domain-specific terms
5. **Subtitle editing**: Let users correct errors in auto-generated subtitles

### Phase 3 Features

1. **Real-time translation**: Translate subtitles to other languages
2. **Subtitle styling**: Customize font, size, color, position
3. **Export subtitles**: Download SRT files for offline use
4. **Subtitle search**: Search video content by subtitle text
5. **Analytics**: Track subtitle usage and accuracy

## Migration Strategy

### Backward Compatibility

- Existing manual subtitle system remains unchanged
- Auto-generated subtitles are additive feature
- No breaking changes to existing APIs

### Rollout Plan

1. **Phase 1**: Release to beta testers (10% of users)
2. **Phase 2**: Monitor performance and accuracy
3. **Phase 3**: Gradual rollout to all users (25%, 50%, 100%)
4. **Phase 4**: Make auto-generation default option

### Rollback Plan

- Feature flag to disable auto-generation
- Fallback to manual subtitles only
- Clear cache if issues detected
- Revert to previous app version if critical bugs

## Success Metrics

### Key Performance Indicators (KPIs)

1. **Adoption Rate**: % of users enabling auto-generated subtitles
2. **Accuracy**: User-reported accuracy (survey)
3. **Performance**: Average generation time per video
4. **Cache Hit Rate**: % of subtitle loads from cache vs regeneration
5. **Error Rate**: % of failed subtitle generations
6. **User Satisfaction**: Rating for subtitle quality (1-5 stars)

### Target Metrics

- Adoption rate: > 40% within 3 months
- Accuracy: > 85% user satisfaction
- Generation time: < 10 seconds for 10-minute video
- Cache hit rate: > 70%
- Error rate: < 5%
- User satisfaction: > 4.0 / 5.0

## Conclusion

This design provides a comprehensive, free, offline solution for automatic subtitle generation using Vosk speech recognition. The architecture is modular, testable, and scalable. The implementation prioritizes user experience with fast generation, intelligent caching, and graceful error handling. The system integrates seamlessly with existing manual subtitles while providing a path for future enhancements.
