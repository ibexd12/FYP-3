# Implementation Plan - Auto Speech-to-Text Subtitle Generation

- [x] 1. Set up project dependencies and configuration


  - Add required packages to pubspec.yaml: vosk_flutter, ffmpeg_kit_flutter, path_provider, http
  - Configure Android permissions in AndroidManifest.xml
  - Configure iOS permissions in Info.plist
  - _Requirements: 3.1, 9.1_

- [ ] 2. Implement Vosk Model Manager
- [x] 2.1 Create VoskModelManager class with download functionality


  - Implement model download with progress tracking
  - Implement checksum verification for model integrity
  - Implement model storage in app directory
  - Handle download errors and retry logic
  - _Requirements: 9.1, 9.2, 9.3, 9.4_

- [ ]* 2.2 Write unit tests for VoskModelManager
  - Test model download progress calculation
  - Test model existence checking
  - Test error handling for failed downloads
  - _Requirements: 9.1, 9.2, 9.4_

- [ ] 3. Implement Subtitle Cache Service
- [x] 3.1 Create SubtitleCacheService class


  - Implement save subtitle to local storage
  - Implement load subtitle from cache
  - Implement cache existence checking
  - Implement cache metadata tracking (size, timestamp)
  - _Requirements: 4.1, 4.2, 4.3, 4.4_

- [x] 3.2 Implement cache size management with LRU eviction

  - Track cache size and last accessed time
  - Implement automatic deletion of oldest entries when exceeding 100MB
  - Implement manual cache clearing
  - _Requirements: 4.5_

- [ ]* 3.3 Write property test for cache hit consistency
  - **Property 2: Cache hit consistency**
  - **Validates: Requirements 4.2, 4.3**

- [ ]* 3.4 Write property test for cache size management
  - **Property 9: Cache size management**
  - **Validates: Requirements 4.5**

- [ ] 4. Implement SRT subtitle data models and parsing
- [x] 4.1 Create SrtSubtitle and SrtEntry classes


  - Implement SRT parsing from string
  - Implement SRT formatting to string
  - Implement timestamp formatting (HH:MM:SS,mmm)
  - Implement subtitle lookup by timestamp
  - _Requirements: 4.4, 2.2_

- [ ]* 4.2 Write property test for SRT format validity
  - **Property 3: SRT format validity**
  - **Validates: Requirements 4.4**

- [ ]* 4.3 Write unit tests for SRT parsing and formatting
  - Test parsing valid SRT content
  - Test handling malformed SRT
  - Test timestamp formatting accuracy
  - Test sequential index generation
  - _Requirements: 4.4_

- [ ] 5. Implement Audio Extractor Service
- [x] 5.1 Create AudioExtractorService class using FFmpeg


  - Implement audio extraction from video URL
  - Implement audio chunking (1-2 second chunks)
  - Implement audio format conversion (16kHz mono WAV)
  - Implement cleanup of temporary audio files
  - _Requirements: 5.1, 5.2, 5.5_

- [ ]* 5.2 Write property test for audio chunk processing completeness
  - **Property 4: Audio chunk processing completeness**
  - **Validates: Requirements 5.1**

- [ ]* 5.3 Write unit tests for audio extraction
  - Test chunk size calculation
  - Test timestamp calculation for chunks
  - Test temporary file cleanup
  - _Requirements: 5.1, 5.5_

- [ ] 6. Implement Speech-to-Text Service with Vosk
- [x] 6.1 Create SpeechToTextService class


  - Implement Vosk initialization with model
  - Implement audio chunk processing with Vosk
  - Implement transcription result with confidence scores
  - Implement confidence threshold filtering (< 50%)
  - Handle speech recognition errors gracefully
  - _Requirements: 3.1, 7.5_

- [x] 6.2 Implement streaming subtitle generation

  - Process audio chunks in real-time
  - Generate SubtitleSegment objects with timestamps
  - Filter low-confidence results
  - Handle silent audio (no transcription)
  - _Requirements: 2.1, 2.2, 7.4, 7.5_

- [ ]* 6.3 Write property test for confidence threshold filtering
  - **Property 8: Confidence threshold filtering**
  - **Validates: Requirements 7.5**

- [ ]* 6.4 Write unit tests for speech recognition
  - Test Vosk initialization
  - Test audio chunk processing
  - Test confidence filtering
  - Test error handling
  - _Requirements: 3.1, 7.5_

- [ ] 7. Implement Subtitle Generation Orchestrator
- [x] 7.1 Create SubtitleGenerationOrchestrator class


  - Implement generation state management (idle, processing, completed, error)
  - Implement cache checking before generation
  - Coordinate audio extraction and speech recognition
  - Implement progress tracking and reporting
  - Handle cancellation of ongoing generation
  - _Requirements: 1.3, 1.4, 6.1, 6.2_

- [x] 7.2 Implement complete generation flow

  - Check cache first (fast path)
  - Extract audio if cache miss
  - Process audio with Vosk
  - Format results as SRT
  - Save to cache
  - Return subtitle content
  - _Requirements: 1.3, 4.1, 4.2_

- [ ]* 7.3 Write property test for progress monotonicity
  - **Property 7: Progress monotonicity**
  - **Validates: Requirements 6.2**

- [ ]* 7.4 Write property test for resource cleanup
  - **Property 6: Resource cleanup**
  - **Validates: Requirements 5.5**

- [ ] 8. Implement UI components for model download
- [ ] 8.1 Create model download dialog widget
  - Display download prompt with size information (40MB)
  - Show download progress bar with percentage
  - Display estimated time remaining
  - Show WiFi warning for data usage
  - Handle download cancellation
  - _Requirements: 9.1, 9.2_

- [ ] 8.2 Integrate model download into app initialization
  - Check model on first subtitle request
  - Trigger download dialog if model missing
  - Block subtitle generation until model ready
  - _Requirements: 9.1, 9.3_

- [ ] 9. Enhance Room Detail Screen with auto-generated subtitle support
- [x] 9.1 Update subtitle selector dialog


  - Add "English (Auto-generated)" option with robot emoji
  - Separate manual and auto-generated subtitles visually
  - Add disclaimer about auto-generated accuracy
  - Handle selection of auto-generated option
  - _Requirements: 1.2, 8.1, 8.2, 8.3_

- [x] 9.2 Implement subtitle generation UI flow

  - Show "Generating subtitles..." progress indicator
  - Display progress percentage during generation
  - Show success message when complete
  - Show error message with retry option on failure
  - Handle loading cached subtitles (instant)
  - _Requirements: 1.4, 6.1, 6.2, 6.3, 6.4_

- [x] 9.3 Integrate SubtitleGenerationOrchestrator

  - Call orchestrator when auto-generated subtitle selected
  - Listen to generation state stream
  - Update UI based on state changes
  - Handle cancellation when user navigates away
  - _Requirements: 1.3, 1.4, 1.5_

- [x] 9.4 Implement subtitle display with synchronization

  - Load generated SRT content into SubtitleWrapper
  - Ensure synchronization with video playback (< 500ms)
  - Handle pause/resume of video
  - Display subtitles at correct font size (14.0) and position (60px from bottom)
  - _Requirements: 2.2, 2.3, 2.4, 2.5_

- [ ]* 9.5 Write property test for subtitle synchronization accuracy
  - **Property 1: Subtitle synchronization accuracy**
  - **Validates: Requirements 2.2**

- [ ] 10. Implement hybrid subtitle system (manual + auto-generated)
- [x] 10.1 Update subtitle loading logic


  - Check for manual subtitles first
  - Check for auto-generated subtitles second
  - Display both options in selector if both exist
  - Label manual subtitles as "English (Manual)"
  - Label auto-generated as "English (Auto-generated)"
  - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5_

- [ ]* 10.2 Write property test for subtitle source distinction
  - **Property 10: Subtitle source distinction**
  - **Validates: Requirements 8.1, 8.2, 8.3**

- [ ] 11. Implement error handling and recovery
- [ ] 11.1 Add error handling for all services
  - Handle model download failures with retry
  - Handle audio extraction errors gracefully
  - Handle speech recognition timeouts
  - Handle cache storage errors
  - Implement exponential backoff for retries
  - _Requirements: 6.3_

- [ ] 11.2 Implement user-facing error messages
  - Show specific error messages for each failure type
  - Provide retry buttons where applicable
  - Offer fallback to manual subtitles if available
  - Log errors for debugging
  - _Requirements: 6.3_

- [ ] 12. Optimize performance and resource usage
- [ ] 12.1 Implement background processing
  - Run speech recognition on separate isolate
  - Avoid blocking UI thread during processing
  - Implement proper isolate communication
  - _Requirements: 5.2_

- [ ] 12.2 Implement resource monitoring and limits
  - Monitor CPU usage during generation
  - Monitor memory usage during generation
  - Implement throttling if resources exceed limits
  - Stop processing immediately when subtitles disabled
  - _Requirements: 5.3, 5.4, 5.5_

- [ ] 13. Add generation progress and status indicators
- [ ] 13.1 Create progress indicator widgets
  - Create "Generating subtitles..." banner
  - Create progress bar with percentage
  - Create status messages (extracting audio, processing, etc.)
  - Create success/error toast messages
  - _Requirements: 6.1, 6.2, 6.4_

- [ ] 13.2 Integrate progress indicators into Room Detail Screen
  - Show progress during generation
  - Update progress in real-time
  - Show completion message
  - Auto-hide after 2 seconds
  - _Requirements: 6.1, 6.2, 6.4, 6.5_

- [ ] 14. Implement caching optimizations
- [ ] 14.1 Add cache preloading
  - Check cache when room loads
  - Preload cached subtitles in background
  - Show "Cached" indicator for available subtitles
  - _Requirements: 4.2, 6.5_

- [ ] 14.2 Implement cache metadata tracking
  - Track last accessed time for LRU eviction
  - Track file sizes for cache size management
  - Store metadata in JSON file
  - _Requirements: 4.5_

- [ ] 15. Add subtitle quality improvements
- [ ] 15.1 Implement post-processing filters
  - Remove duplicate consecutive subtitles
  - Merge short subtitle segments (< 1 second)
  - Capitalize first letter of sentences
  - Add basic punctuation inference
  - _Requirements: 2.1_

- [ ] 15.2 Handle edge cases
  - Handle videos with no speech (music only)
  - Handle videos with multiple speakers
  - Handle videos with background noise
  - Handle videos with non-English speech
  - _Requirements: 7.1, 7.2, 7.3, 7.4_

- [ ] 16. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 17. Create user documentation
- [ ] 17.1 Create user guide for auto-generated subtitles
  - Document how to enable auto-generated subtitles
  - Document model download process
  - Document expected accuracy and limitations
  - Document troubleshooting steps
  - _Requirements: 1.1, 1.2, 1.3_

- [ ] 17.2 Create developer documentation
  - Document architecture and component interactions
  - Document API interfaces for each service
  - Document testing strategy and property tests
  - Document performance optimization techniques
  - _Requirements: All_

- [ ] 18. Final integration testing and polish
- [ ] 18.1 Test complete user flow
  - Test first-time subtitle generation
  - Test cached subtitle loading
  - Test switching between manual and auto subtitles
  - Test error scenarios (network failure, storage full)
  - Test on multiple devices (high-end, low-end)
  - _Requirements: All_

- [ ] 18.2 Performance testing and optimization
  - Measure generation time for various video lengths
  - Measure memory usage during generation
  - Measure battery impact
  - Optimize bottlenecks if needed
  - _Requirements: 5.3, 5.4, 10.1, 10.2, 10.3_

- [ ] 19. Final Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.
