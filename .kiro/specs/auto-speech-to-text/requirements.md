# Requirements Document

## Introduction

This document specifies the requirements for an automatic speech-to-text subtitle generation system for the SwiftShare video streaming application. The system will automatically generate English subtitles from video audio in real-time using free, offline speech recognition technology (Vosk), eliminating the need for manual subtitle uploads by administrators.

## Glossary

- **SwiftShare**: The video streaming application that allows users to watch videos together in rooms
- **Vosk**: An open-source, offline speech recognition toolkit used for converting audio to text
- **SRT Format**: SubRip Subtitle format, a standard subtitle file format with timestamps
- **Audio Extraction**: The process of separating audio stream from video content
- **Subtitle Cache**: Local storage system for saving generated subtitles for reuse
- **Room Host**: The user who creates and manages a video watching room
- **Auto-generated Subtitles**: Subtitles created automatically by speech recognition, not manually uploaded

## Requirements

### Requirement 1

**User Story:** As a room host, I want to enable automatic English subtitles for any video, so that viewers can follow along without requiring admin to upload subtitle files.

#### Acceptance Criteria

1. WHEN a room host plays a video THEN the system SHALL display a subtitle button in the app bar
2. WHEN the host clicks the subtitle button THEN the system SHALL show a dialog with subtitle language options including "English (Auto-generated)"
3. WHEN the host selects "English (Auto-generated)" THEN the system SHALL begin generating subtitles from the video audio
4. WHEN subtitle generation is in progress THEN the system SHALL display a progress indicator showing generation status
5. WHEN subtitle generation completes THEN the system SHALL display the generated subtitles synchronized with video playback

### Requirement 2

**User Story:** As a room viewer, I want to see accurate real-time subtitles, so that I can understand the video content even without sound.

#### Acceptance Criteria

1. WHEN auto-generated subtitles are enabled THEN the system SHALL display subtitle text with 85-95% accuracy for clear English speech
2. WHEN the video plays THEN the system SHALL synchronize subtitle display with video timestamp within 500 milliseconds
3. WHEN the video is paused THEN the system SHALL pause subtitle generation and display
4. WHEN the video is resumed THEN the system SHALL resume subtitle generation from the current timestamp
5. WHILE subtitles are displayed THEN the system SHALL render text at 14.0 font size positioned 60 pixels from the bottom

### Requirement 3

**User Story:** As a system administrator, I want the speech recognition to work offline without API costs, so that the application remains free to operate at scale.

#### Acceptance Criteria

1. THE system SHALL use Vosk speech recognition engine for audio-to-text conversion
2. THE system SHALL download and cache the Vosk English model (40MB) on first use
3. THE system SHALL process audio locally on the device without sending data to external servers
4. THE system SHALL operate without requiring internet connectivity after initial model download
5. THE system SHALL not incur any per-request API costs for speech recognition

### Requirement 4

**User Story:** As a room host, I want generated subtitles to be cached, so that rewatching the same video loads subtitles instantly without regeneration.

#### Acceptance Criteria

1. WHEN subtitles are generated for a video THEN the system SHALL save the subtitle file to local cache storage
2. WHEN a user requests subtitles for a previously processed video THEN the system SHALL load subtitles from cache within 1 second
3. WHEN cached subtitles exist THEN the system SHALL not regenerate subtitles for that video
4. THE system SHALL store cached subtitles in SRT format with filename pattern: {videoId}_en_auto.srt
5. THE system SHALL manage cache storage to prevent exceeding 100MB total cache size

### Requirement 5

**User Story:** As a developer, I want the audio extraction to work efficiently, so that subtitle generation does not significantly impact device performance or battery life.

#### Acceptance Criteria

1. THE system SHALL extract audio from video in chunks of 1-2 seconds duration
2. THE system SHALL process audio chunks asynchronously without blocking the UI thread
3. WHEN subtitle generation is active THEN the system SHALL consume no more than 15% additional CPU resources
4. WHEN subtitle generation is active THEN the system SHALL consume no more than 50MB additional memory
5. WHEN the user disables subtitles THEN the system SHALL immediately stop audio extraction and processing

### Requirement 6

**User Story:** As a room host, I want clear feedback during subtitle generation, so that I understand the system is working and know when subtitles will appear.

#### Acceptance Criteria

1. WHEN subtitle generation starts THEN the system SHALL display a message "Generating subtitles..."
2. WHILE subtitle generation is in progress THEN the system SHALL show a progress percentage updated every 2 seconds
3. WHEN subtitle generation encounters an error THEN the system SHALL display an error message with the reason
4. WHEN subtitle generation completes THEN the system SHALL display a success message for 2 seconds
5. WHEN cached subtitles are loaded THEN the system SHALL display "Subtitles loaded" message for 1 second

### Requirement 7

**User Story:** As a room viewer, I want subtitles to handle various audio conditions, so that I can still benefit from subtitles even with background noise or accents.

#### Acceptance Criteria

1. WHEN video audio contains background noise THEN the system SHALL attempt to recognize speech and display available text
2. WHEN video audio contains multiple speakers THEN the system SHALL transcribe all audible speech without speaker identification
3. WHEN video audio contains non-English speech THEN the system SHALL not display incorrect English text
4. WHEN video audio is silent or contains only music THEN the system SHALL not display any subtitle text
5. WHEN speech recognition confidence is below 50% THEN the system SHALL not display that text segment

### Requirement 8

**User Story:** As a system architect, I want the subtitle system to integrate seamlessly with existing manual subtitle uploads, so that admins can still provide high-quality subtitles when needed.

#### Acceptance Criteria

1. WHEN a video has both manual and auto-generated subtitles THEN the system SHALL display both options in the subtitle selector
2. WHEN a video has manual English subtitles THEN the system SHALL label them as "English (Manual)"
3. WHEN a video has auto-generated subtitles THEN the system SHALL label them as "English (Auto-generated)"
4. WHEN the user selects manual subtitles THEN the system SHALL load them from the server
5. WHEN the user selects auto-generated subtitles THEN the system SHALL load them from cache or generate them

### Requirement 9

**User Story:** As a mobile user, I want the Vosk model to download efficiently, so that I can start using subtitles without long wait times or excessive data usage.

#### Acceptance Criteria

1. WHEN the user first enables auto-generated subtitles THEN the system SHALL prompt to download the 40MB Vosk model
2. WHILE the model is downloading THEN the system SHALL display download progress with percentage and estimated time
3. WHEN the model download completes THEN the system SHALL save the model to persistent storage
4. WHEN the model download fails THEN the system SHALL allow the user to retry the download
5. THE system SHALL download the model only once and reuse it for all future subtitle generations

### Requirement 10

**User Story:** As a room host, I want subtitle generation to start quickly, so that I do not have to wait long before subtitles appear on screen.

#### Acceptance Criteria

1. WHEN auto-generated subtitles are enabled THEN the system SHALL display the first subtitle within 5 seconds
2. WHEN the video is already playing THEN the system SHALL catch up to the current timestamp within 10 seconds
3. WHEN subtitle generation catches up to live playback THEN the system SHALL display subtitles in real-time with less than 1 second delay
4. THE system SHALL process audio at a rate of at least 1x playback speed
5. THE system SHALL prioritize processing audio near the current playback position
