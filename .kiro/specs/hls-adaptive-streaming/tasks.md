# Implementation Plan: HLS Adaptive Bitrate Streaming

## Task List

- [x] 1. Backend: Set up HLS infrastructure and database models



  - Update Files entity with HLS fields (IsHLSEnabled, HLSMasterPlaylistUrl, HLSQualities, TranscodingStatus, TranscodingProgress)
  - Create TranscodingJob entity with all required fields
  - Create HLSQualityVariant model class
  - Add TranscodingJobs repository interface and implementation
  - Update database context to include TranscodingJobs collection





  - _Requirements: 1.8, 6.1, 6.2_

- [ ] 2. Backend: Implement HLS transcoding service
  - [ ] 2.1 Create IHLSTranscodingService interface
    - Define TranscodeToHLSAsync method signature
    - Define GetAvailableQualitiesAsync method



    - Define IsTranscodingCompleteAsync method
    - Define GetMasterPlaylistUrlAsync method
    - Define DeleteHLSFilesAsync method
    - _Requirements: 1.1, 1.2, 1.3_

  - [x] 2.2 Implement HLSTranscodingService class

    - Implement video quality detection logic
    - Implement FFmpeg command builder for multi-quality transcoding
    - Implement master playlist generation
    - Implement media playlist generation for each quality
    - Implement progress reporting mechanism
    - Implement cleanup on failure

    - _Requirements: 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.9, 1.10_

  - [ ] 2.3 Implement FFmpeg integration
    - Create FFmpeg process wrapper
    - Parse FFmpeg output for progress tracking
    - Handle FFmpeg errors and exit codes
    - Implement hardware acceleration detection
    - _Requirements: 1.2, 1.6, 1.7, 8.5_

  - [ ] 2.4 Implement file management
    - Create HLS directory structure (/hls/{videoId}/)
    - Implement file cleanup on transcoding failure
    - Implement disk space checking before transcoding
    - Set appropriate file permissions
    - _Requirements: 6.1, 6.2, 6.3, 6.4, 6.5, 6.7_

- [ ] 3. Backend: Implement transcoding queue system
  - [ ] 3.1 Create ITranscodingQueue interface
    - Define EnqueueAsync method
    - Define DequeueAsync method
    - Define GetPendingJobsAsync method
    - Define UpdateJobStatusAsync method
    - Define GetJobByVideoIdAsync method
    - _Requirements: 8.1, 8.2_

  - [ ] 3.2 Implement TranscodingQueue with MongoDB
    - Implement FIFO queue logic
    - Implement job status tracking
    - Implement concurrent access handling
    - Implement retry logic with exponential backoff
    - _Requirements: 8.1, 8.2, 8.8_

  - [ ] 3.3 Create background worker for processing queue
    - Implement hosted service for background processing
    - Implement job dequeuing and processing loop
    - Implement error handling and retry logic
    - Implement graceful shutdown
    - _Requirements: 8.1, 8.2, 8.8_

- [ ] 4. Backend: Update FileService for HLS integration
  - Modify UploadVideoAsync to queue transcoding jobs
  - Add logic to check if video should be transcoded
  - Update video metadata with HLS information
  - Implement fallback to original video if HLS unavailable
  - _Requirements: 1.1, 1.8, 7.1_

- [ ] 5. Backend: Create HLS API controller
  - [ ] 5.1 Implement GET /api/hls/status/{videoId} endpoint
    - Return transcoding status and progress
    - Return available quality variants
    - _Requirements: 9.1, 9.2_

  - [ ] 5.2 Implement GET /api/hls/qualities/{videoId} endpoint
    - Return list of available quality variants
    - Include bitrate and resolution information
    - _Requirements: 9.3_

  - [ ] 5.3 Implement POST /api/hls/retranscode/{videoId} endpoint (Admin only)
    - Validate admin permissions
    - Queue new transcoding job
    - Return job status
    - _Requirements: 9.4, 9.5_

  - [ ] 5.4 Implement GET /api/hls/playlist/{videoId} endpoint
    - Return master playlist URL
    - Handle transcoding in progress case
    - _Requirements: 2.1, 7.3_

- [ ] 6. Backend: Configure static file serving for HLS
  - Configure ASP.NET Core to serve HLS files from /wwwroot/hls/
  - Set appropriate CORS headers for cross-origin requests
  - Set cache-control headers (no-cache for playlists, 1 hour for segments)
  - Set content-type headers for M3U8 files
  - Enable HTTP range request support
  - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7_

- [ ] 7. Backend: Implement error handling and logging
  - Add comprehensive logging for transcoding process
  - Implement error recovery mechanisms
  - Add monitoring for disk space
  - Implement cleanup for failed transcoding jobs
  - _Requirements: 1.7, 6.4, 7.1, 7.2, 7.3, 7.4, 7.10_

- [ ] 8. Checkpoint - Backend testing
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 9. Frontend: Create HLS video player models
  - Create HLSVideoInfo model class
  - Create QualityOption model class
  - Create TranscodingStatus enum
  - Add JSON serialization/deserialization
  - _Requirements: 10.1_

- [ ] 10. Frontend: Implement HLS API service
  - [ ] 10.1 Create HLSApiService class
    - Implement getTranscodingStatus method
    - Implement getAvailableQualities method
    - Implement getMasterPlaylistUrl method
    - Implement retranscodeVideo method (admin)
    - _Requirements: 9.1, 9.2, 9.3, 9.4_

  - [ ] 10.2 Add error handling for API calls
    - Handle network errors
    - Handle transcoding in progress state
    - Handle HLS unavailable fallback
    - _Requirements: 7.1, 7.3, 7.8_

- [ ] 11. Frontend: Implement bandwidth monitor
  - Create BandwidthMonitor class
  - Implement segment download timing
  - Implement speed calculation and averaging
  - Implement quality recommendation logic
  - _Requirements: 3.1, 3.2, 3.3_

- [ ] 12. Frontend: Create HLS video player widget
  - [ ] 12.1 Create HLSVideoPlayer stateful widget
    - Initialize video player with master playlist URL
    - Load and parse master playlist
    - Extract available quality variants
    - Initialize bandwidth monitor
    - _Requirements: 2.1, 10.1, 10.2_

  - [ ] 12.2 Implement adaptive bitrate switching
    - Monitor bandwidth during playback
    - Implement quality switching logic
    - Maintain playback position during switch
    - Buffer next segment before switching
    - Display quality change notification
    - _Requirements: 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8_

  - [ ] 12.3 Implement buffering and error handling
    - Show buffering indicator when loading
    - Handle segment download failures with retry
    - Implement automatic resume after buffering
    - Handle network timeout gracefully
    - _Requirements: 3.9, 3.10, 7.5, 7.6, 7.9_

- [ ] 13. Frontend: Create quality selector UI
  - Create QualitySelector bottom sheet widget
  - Display "Auto" option for adaptive bitrate
  - Display available quality options with bitrate info
  - Show current quality with checkmark
  - Disable unavailable quality options
  - Remember quality preference for session
  - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.10_

- [ ] 14. Frontend: Implement manual quality selection
  - Add quality button to video player controls
  - Implement quality switching on user selection
  - Maintain playback position during manual switch
  - Disable adaptive bitrate when manual quality selected
  - Re-enable adaptive bitrate when "Auto" selected
  - _Requirements: 4.4, 4.5, 4.6, 4.9_

- [ ] 15. Frontend: Update room detail screen for HLS
  - [ ] 15.1 Integrate HLS video player
    - Replace current video player with HLS player
    - Check if video has HLS available
    - Fall back to original video if HLS unavailable
    - Show transcoding progress if in progress
    - _Requirements: 7.1, 7.3, 7.8, 10.1_

  - [ ] 15.2 Implement room synchronization with HLS
    - Update sync logic to use absolute timestamps
    - Handle quality variant differences in sync
    - Maintain sync during quality switching
    - Account for buffering in sync calculations
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 5.8, 5.9, 5.10_

- [ ] 16. Frontend: Add mobile-specific optimizations
  - Detect network type (Wi-Fi vs Mobile)
  - Default to lower quality on mobile network
  - Default to higher quality on Wi-Fi
  - Adjust quality when network type changes
  - Implement background playback support
  - _Requirements: 10.3, 10.4, 10.5, 10.9_

- [ ] 17. Admin Dashboard: Add HLS management UI
  - [ ] 17.1 Update video list to show transcoding status
    - Display status badge (Pending, In Progress, Completed, Failed)
    - Show progress percentage for in-progress jobs
    - Add filter for transcoding status
    - _Requirements: 9.1, 9.2_

  - [ ] 17.2 Create video details page with HLS info
    - Display available quality variants
    - Show file sizes for each quality
    - Display total HLS storage used
    - Show transcoding completion time
    - _Requirements: 9.3, 9.6_

  - [ ] 17.3 Add transcoding management controls
    - Add "Retry Transcoding" button for failed jobs
    - Add "Re-transcode" button for completed videos
    - Show transcoding error messages
    - Display transcoding logs
    - _Requirements: 9.4, 9.5, 9.10_

  - [ ] 17.4 Create transcoding queue dashboard
    - Display queue length and estimated completion time
    - Show currently processing job
    - Display recent transcoding history
    - Add system stats (storage, CPU usage)
    - _Requirements: 9.7, 9.8_

- [ ] 18. Testing and validation
  - [ ] 18.1 Test video upload and transcoding
    - Upload various video formats
    - Verify all quality variants are created
    - Verify playlists are valid M3U8 format
    - Test transcoding progress reporting
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5_

  - [ ] 18.2 Test HLS playback
    - Test playback on different devices
    - Verify adaptive bitrate switching works
    - Test manual quality selection
    - Verify smooth quality transitions
    - _Requirements: 3.2, 3.3, 3.4, 3.5, 4.4, 4.5, 4.6_

  - [ ] 18.3 Test room synchronization
    - Create room with HLS video
    - Join as member with different quality
    - Verify sync works across qualities
    - Test quality switching during sync
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7_

  - [ ] 18.4 Test error scenarios
    - Test transcoding failure handling
    - Test segment download failures
    - Test network timeout recovery
    - Test fallback to original video
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6_

- [ ] 19. Performance optimization
  - Implement segment caching
  - Enable HTTP/2 for segment delivery
  - Optimize FFmpeg settings for speed
  - Test concurrent transcoding performance
  - Monitor and optimize bandwidth usage
  - _Requirements: 8.3, 8.4, 8.5, 8.6, 8.9_

- [ ] 20. Documentation and deployment
  - Document HLS setup and configuration
  - Create admin guide for HLS management
  - Document troubleshooting steps
  - Update deployment guide with HLS requirements
  - Create user guide for quality selection

- [ ] 21. Final checkpoint - Complete system testing
  - Ensure all tests pass, ask the user if questions arise.

---

## Implementation Notes

### Prerequisites
- FFmpeg must be installed on the server
- Sufficient disk space for HLS files (3-4x original video size)
- Background worker service configured

### Estimated Timeline
- Backend implementation: 2-3 weeks
- Frontend implementation: 1-2 weeks
- Testing and optimization: 1 week
- **Total: 4-6 weeks**

### Dependencies
- Existing FFmpegService can be extended for HLS
- Existing FileService will be updated
- Existing video player infrastructure will be replaced

### Testing Strategy
- Unit tests for transcoding service
- Integration tests for end-to-end flow
- Performance tests for concurrent streaming
- Mobile device testing for adaptive bitrate

### Rollout Plan
1. Deploy backend with HLS support
2. Test with admin uploads
3. Gradually enable HLS for new videos
4. Optionally re-transcode existing videos
5. Monitor performance and adjust

---

## Success Criteria

✅ Videos automatically transcode to multiple quality variants
✅ HLS playlists are correctly generated and served
✅ Adaptive bitrate switching works smoothly
✅ Manual quality selection functions correctly
✅ Room synchronization works across quality variants
✅ Error handling provides graceful fallbacks
✅ Admin dashboard shows transcoding status
✅ Mobile app plays HLS videos natively
✅ Performance is acceptable under load
✅ Storage and bandwidth usage is monitored

---

**Ready to start implementation!** 🚀

The task list provides a clear, step-by-step path to implement HLS adaptive bitrate streaming. Each task builds on previous tasks and includes specific requirements references.
