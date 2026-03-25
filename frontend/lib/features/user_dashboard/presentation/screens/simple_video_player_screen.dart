import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subtitle_wrapper_package/subtitle_wrapper_package.dart';
import '../../data/services/content_hub_service.dart';
import '../../data/services/content_webrtc_service.dart';
import '../../data/services/content_p2p_manager.dart';
import '../../data/services/content_peer_tracker.dart';
import '../../../rooms/data/datasources/subtitle_api_service.dart';
import '../../../rooms/data/models/subtitle_model.dart' as app_sub;
import '../../../rooms/data/models/srt_subtitle.dart';
import '../../data/services/offline_media_service.dart';

class SimpleVideoPlayerScreen extends StatefulWidget {
  final String videoId;
  final String title;
  final String videoUrl;
  final VoidCallback? onVideoEnded; // NEW: Callback for auto-play next
  final int? introEndSeconds; // NEW: Skip intro feature (e.g., 90 seconds)

  const SimpleVideoPlayerScreen({
    super.key,
    required this.videoId,
    required this.title,
    required this.videoUrl,
    this.onVideoEnded, // NEW
    this.introEndSeconds, // NEW
  });

  @override
  State<SimpleVideoPlayerScreen> createState() => _SimpleVideoPlayerScreenState();
}

class _SimpleVideoPlayerScreenState extends State<SimpleVideoPlayerScreen> {
  late VideoPlayerController _videoPlayerController;
  ChewieController? _chewieController;
  bool _isLoading = true;
  String? _error;
  
  // P2P Services
  ContentHubService? _hubService;
  ContentWebRTCService? _webrtcService;
  ContentP2PManager? _p2pManager;
  ContentPeerTracker? _peerTracker;
  
  // P2P State
  bool _p2pEnabled = false;
  int _peerCount = 0;
  int _connectedPeerCount = 0;
  double _p2pRatio = 0.0;
  String? _userId;
  bool _p2pInitialized = false; // Track if P2P init was attempted
  String _p2pStatus = 'init'; // init, connecting, connected, error

  List<app_sub.Subtitle> _availableSubtitles = [];
  app_sub.Subtitle? _selectedSubtitleMeta;
  SrtSubtitle? _selectedSrt;
  bool _subtitlesEnabled = false;
  String _currentSubtitleText = '';
  SubtitleController? _subtitleController;
  bool _isDownloaded = false;
  bool _isDownloading = false;
  int _downloadProgress = 0;
  bool _showSkipIntroButton = false; // NEW: Show skip intro button

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    try {
      print('═══════════════════════════════════════');
      print('🎬 VIDEO PLAYER: STARTING INITIALIZATION');
      print('═══════════════════════════════════════');
      
      // Get user ID for P2P from SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      _userId = prefs.getString('userId');
      
      print('🔍 Video Player: Retrieved userId from SharedPreferences: $_userId');
      print('🔍 Video Player: Video ID: ${widget.videoId}');
      print('🔍 Video Player: Video URL: ${widget.videoUrl}');
      
      // Initialize P2P services
      print('🚀 Video Player: Starting P2P initialization...');
      await _initializeP2P();
      print('✅ Video Player: P2P initialization complete');
      
      String playerUrl = widget.videoUrl;
      if (_p2pManager != null && _p2pManager!.localUrl != null) {
        playerUrl = _p2pManager!.localUrl!;
        print('🔗 VIDEO PLAYER: Using Local P2P Proxy: $playerUrl');
      } else {
        print('🔗 VIDEO PLAYER: Using Remote Server: $playerUrl');
      }
      
      _videoPlayerController = VideoPlayerController.networkUrl(
        Uri.parse(playerUrl),
      );

      await _videoPlayerController.initialize();
      _videoPlayerController.addListener(_onVideoTick);
      _videoPlayerController.addListener(_onVideoPositionChanged); // NEW: For skip intro and auto-play
      
      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController,
        autoPlay: true,
        looping: false,
        aspectRatio: _videoPlayerController.value.aspectRatio,
        autoInitialize: true,
        showControls: true,
        allowFullScreen: true,
        allowMuting: true,
        showControlsOnInitialize: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: const Color(0xFF6B73FF),
          handleColor: const Color(0xFF6B73FF),
          backgroundColor: Colors.grey,
          bufferedColor: Colors.grey[300]!,
        ),
        placeholder: Container(
          color: Colors.black,
          child: const Center(
            child: CircularProgressIndicator(
              color: Color(0xFF6B73FF),
            ),
          ),
        ),
        errorBuilder: (context, errorMessage) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  'Error playing video',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    errorMessage,
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          );
        },
      );

      setState(() {
        _isLoading = false;
      });

      _isDownloaded = await OfflineMediaService().isDownloaded(widget.videoId);
      setState(() {});

      await _loadSubtitles();

      // Debug print removed
    } catch (e) {
      // Debug print removed
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadSubtitles() async {
    try {
      final service = SubtitleApiService();
      final subs = await service.getSubtitlesByVideoId(widget.videoId);
      if (!mounted) return;
      setState(() {
        _availableSubtitles = subs.toList();
      });
      if (_availableSubtitles.isNotEmpty) {
        final def = _availableSubtitles.firstWhere((s) => s.isDefault, orElse: () => _availableSubtitles.first);
        await _selectSubtitle(def);
      }
    } catch (_) {}
  }

  Future<void> _selectSubtitle(app_sub.Subtitle meta) async {
    try {
      final service = SubtitleApiService();
      final content = await service.downloadSubtitle(meta.id);
      var cleaned = content.trim().replaceAll('\r\n', '\n');
      cleaned = cleaned.replaceAll(RegExp(r'\n{3,}'), '\n\n');
      final isVtt = meta.format.toLowerCase() == 'vtt' || cleaned.toUpperCase().startsWith('WEBVTT');
      final controller = SubtitleController(
        subtitleUrl: '',
        subtitlesContent: cleaned,
        subtitleType: isVtt ? SubtitleType.webvtt : SubtitleType.srt,
        showSubtitles: true,
      );
      final parsed = _parseSubtitleContent(content);
      if (!mounted) return;
      setState(() {
        _selectedSubtitleMeta = meta;
        _selectedSrt = parsed;
        _subtitleController = controller;
        _subtitlesEnabled = true;
      });
      _onVideoTick();
    } catch (_) {}
  }

  SrtSubtitle _parseSubtitleContent(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toUpperCase().startsWith('WEBVTT')) {
      final lines = trimmed.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
      int idx = 1;
      final entries = <SrtEntry>[];
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i].trim();
        final tsMatch = RegExp(r'^(\d{1,2}:\d{2}(?::\d{2})?[\.,]\d{1,3})\s*-->\s*(\d{1,2}:\d{2}(?::\d{2})?[\.,]\d{1,3})').firstMatch(line);
        if (tsMatch != null) {
          final start = tsMatch.group(1)!;
          final end = tsMatch.group(2)!;
          final textLines = <String>[];
          int j = i + 1;
          while (j < lines.length && !RegExp(r'^(\d{1,2}:\d{2}(?::\d{2})?[\.,]\d{1,3})\s*-->').hasMatch(lines[j].trim())) {
            if (lines[j].trim().isEmpty) break;
            textLines.add(lines[j]);
            j++;
          }
          final entry = SrtEntry(
            index: idx++,
            startTime: _parseTimestampLocal(start.replaceAll('.', ',')),
            endTime: _parseTimestampLocal(end.replaceAll('.', ',')),
            text: textLines.join('\n').trim(),
          );
          entries.add(entry);
          i = j - 1;
        }
      }
      return SrtSubtitle(entries);
    }
    final srtParsed = SrtSubtitle.parse(trimmed);
    if (srtParsed.entries.isNotEmpty) return srtParsed;
    final blocks = trimmed.split(RegExp(r'\n\s*\n'));
    final entries = <SrtEntry>[];
    int idx = 1;
    for (final block in blocks) {
      final lines = block.trim().split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
      if (lines.length < 2) continue;
      final tsLine = lines[0].contains('-->') ? lines[0] : (lines.length > 1 && lines[1].contains('-->') ? lines[1] : '');
      if (tsLine.isEmpty) continue;
      final m = RegExp(r'^(\d{1,2}:\d{2}(?::\d{2})?[\.,]\d{1,3})\s*-->\s*(\d{1,2}:\d{2}(?::\d{2})?[\.,]\d{1,3})').firstMatch(tsLine.trim());
      if (m == null) continue;
      final start = m.group(1)!;
      final end = m.group(2)!;
      final textStartIndex = tsLine == lines[0] ? 1 : 2;
      final text = lines.sublist(textStartIndex).join('\n').trim();
      if (text.isEmpty) continue;
      entries.add(SrtEntry(
        index: idx++,
        startTime: _parseTimestampLocal(start.replaceAll('.', ',')),
        endTime: _parseTimestampLocal(end.replaceAll('.', ',')),
        text: text,
      ));
    }
    return SrtSubtitle(entries);
  }

  Duration _parseTimestampLocal(String timestamp) {
    final normalized = timestamp.replaceAll(',', '.');
    final parts = normalized.split(':');
    if (parts.length < 2) {
      return const Duration(milliseconds: 0);
    }
    final hasHours = parts.length == 3;
    final hours = hasHours ? (int.tryParse(parts[0]) ?? 0) : 0;
    final minutes = int.tryParse(hasHours ? parts[1] : parts[0]) ?? 0;
    final secondsParts = (hasHours ? parts[2] : parts[1]).split('.');
    final seconds = int.tryParse(secondsParts[0]) ?? 0;
    final milliseconds = secondsParts.length > 1
        ? int.tryParse(secondsParts[1].padRight(3, '0').substring(0, 3)) ?? 0
        : 0;
    return Duration(hours: hours, minutes: minutes, seconds: seconds, milliseconds: milliseconds);
  }

  void _onVideoTick() {
    // Keep for potential debug overlay; Chewie handles rendering now
    if (!_subtitlesEnabled || _selectedSrt == null) {
      if (_currentSubtitleText.isNotEmpty) {
        setState(() {
          _currentSubtitleText = '';
        });
      }
      return;
    }
    final pos = _videoPlayerController.value.position;
    final entry = _selectedSrt!.getEntryAtTime(pos);
    final text = entry?.text ?? '';
    if (text != _currentSubtitleText) {
      setState(() {
        _currentSubtitleText = text;
      });
    }
  }

  /// NEW: Monitor video position for skip intro button and auto-play next
  void _onVideoPositionChanged() {
    if (!mounted) return;

    final position = _videoPlayerController.value.position;
    final duration = _videoPlayerController.value.duration;

    // Show skip intro button during intro period
    if (widget.introEndSeconds != null) {
      final shouldShow = position.inSeconds < widget.introEndSeconds! && 
                        position.inSeconds > 3; // Show after 3 seconds
      if (shouldShow != _showSkipIntroButton) {
        setState(() {
          _showSkipIntroButton = shouldShow;
        });
      }
    }

    // Auto-play next when video ends
    if (position >= duration && duration.inSeconds > 0) {
      if (widget.onVideoEnded != null) {
        // Delay slightly to ensure video fully ended
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            widget.onVideoEnded!();
          }
        });
      }
    }
  }

  /// NEW: Skip intro functionality
  void _skipIntro() {
    if (widget.introEndSeconds != null) {
      _videoPlayerController.seekTo(Duration(seconds: widget.introEndSeconds!));
      setState(() {
        _showSkipIntroButton = false;
      });
    }
  }

  /// Start background chunk download to keep P2P active
  void _startBackgroundChunkDownload() {
    if (_p2pManager == null) {
      print('⚠️ Cannot start background download: P2P manager is null');
      return;
    }
    
    print('🔄 Starting background chunk download system...');
    
    // Immediate first download to test the system
    print('📥 Triggering immediate first chunk download...');
    _p2pManager!.downloadNextChunk().then((_) {
      print('✅ First chunk download triggered');
    }).catchError((e) {
      print('❌ First chunk download error: $e');
    });
    
    // Download chunks in background (this keeps P2P connections active)
    Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!mounted || _p2pManager == null) {
        print('⚠️ Stopping background download: widget unmounted or manager null');
        timer.cancel();
        return;
      }
      
      final stats = _p2pManager!.getStats();
      print('📊 P2P Stats: ${stats['downloadedChunks']}/${stats['totalChunks']} chunks, P2P ratio: ${stats['p2pRatio']}%');
      
      // Download next chunk (will try P2P first, then server)
      _p2pManager!.downloadNextChunk().then((_) {
        print('✅ Chunk download cycle complete');
      }).catchError((e) {
        print('⚠️ Background chunk download error: $e');
      });
    });
    
    print('✅ Background chunk download system started');
  }

  /// Initialize P2P services
  Future<void> _initializeP2P() async {
    print('═══════════════════════════════════════');
    print('📡 CONTENT P2P: INITIALIZATION STARTING');
    print('═══════════════════════════════════════');
    
    // Always enable P2P UI (even if initialization fails, show 0 peers)
    if (mounted) {
      setState(() {
        _p2pEnabled = true;
        _p2pStatus = 'init';
      });
      print('✅ Content P2P: UI enabled');
    }
    
    if (_userId == null) {
      print('⚠️ Content P2P: User ID not found, P2P disabled');
      if (mounted) setState(() => _p2pStatus = 'no_user');
      return;
    }
    
    try {
      print('🚀 Content P2P: Initializing for video ${widget.videoId}');
      
      // Step 1: Create services
      if (mounted) setState(() => _p2pStatus = 'creating');
      _hubService = ContentHubService();
      _webrtcService = ContentWebRTCService();
      _p2pManager = ContentP2PManager(
        videoUrl: widget.videoUrl,
        videoId: widget.videoId,
        webrtcService: _webrtcService!,
      );
      print('✅ Step 1: Services created');
      
      // Step 2: Connect to SignalR
      if (mounted) setState(() => _p2pStatus = 'connecting');
      print('📡 Content P2P: Connecting to SignalR hub...');
      await _hubService!.connect();
      print('✅ Step 2: SignalR connected: ${_hubService!.isConnected}');
      
      if (!_hubService!.isConnected) {
        throw Exception('SignalR connection failed');
      }
      
      // Step 3: Initialize P2P manager
      if (mounted) setState(() => _p2pStatus = 'init_manager');
      print('📦 Content P2P: Initializing P2P manager...');
      await _p2pManager!.initialize();
      await _p2pManager!.startLocalServer();
      print('✅ Step 3: P2P manager initialized');
      
      // Step 4: Setup peer tracker
      if (mounted) setState(() => _p2pStatus = 'setup_tracker');
      print('👥 Content P2P: Setting up peer tracker...');
      _peerTracker = ContentPeerTracker(
        videoId: widget.videoId,
        userId: _userId!,
        hubService: _hubService!,
        webrtcService: _webrtcService!,
        p2pManager: _p2pManager!,
      );
      print('✅ Step 4: Peer tracker created');
      
      // Step 5: Setup callbacks
      if (mounted) setState(() => _p2pStatus = 'setup_callbacks');
      _peerTracker!.onPeerCountChanged = (count) {
        print('👥 Content P2P: Peer count changed to $count');
        if (mounted) {
          setState(() {
            _peerCount = count;
          });
        }
      };
      
      _peerTracker!.onPeerConnectionChanged = (peerId, connected) {
        print('🔗 Content P2P: Peer $peerId connection status: $connected');
        if (mounted) {
          setState(() {
            if (connected) {
              _connectedPeerCount++;
            } else {
              if (_connectedPeerCount > 0) _connectedPeerCount--;
            }
          });
        }
      };
      
      _p2pManager!.onStatsUpdate = (stats) {
        if (mounted) {
          setState(() {
            _p2pRatio = stats['p2pRatio'] ?? 0.0;
            // Update debug info
            if (stats.containsKey('peerChunksDebug')) {
               _p2pStatus = 'Ready. Peers have chunks: ${stats['peerChunksDebug']}';
            }
          });
        }
      };
      print('✅ Step 5: Callbacks setup');
      
      // Step 6: Initialize peer tracker (joins video)
      if (mounted) setState(() => _p2pStatus = 'joining');
      print('👥 Content P2P: Initializing peer tracker...');
      
      // Add delay to ensure SignalR connection is fully stable
      await Future.delayed(const Duration(milliseconds: 500));
      
      await _peerTracker!.initialize();
      print('✅ Step 6: Peer tracker initialized');
      
      // Wait a bit for peer discovery
      await Future.delayed(const Duration(seconds: 2));
      print('✅ Step 6: Peer discovery window complete');
      
      // Step 7: Start downloading chunks in background to keep P2P active
      if (mounted) setState(() => _p2pStatus = 'downloading');
      print('📥 Content P2P: Starting background chunk download...');
      _startBackgroundChunkDownload();
      print('✅ Step 7: Background download started');
      
      // Success!
      if (mounted) {
        setState(() {
          _p2pInitialized = true;
          _p2pStatus = 'ready';
        });
      }
      print('✅ Content P2P: Full initialization complete!');
    } catch (e, stackTrace) {
      print('❌ Content P2P: Initialization failed: $e');
      print('❌ Content P2P: Stack trace: $stackTrace');
      
      if (mounted) setState(() => _p2pStatus = 'error: ${e.toString().substring(0, 20)}');
      
      // Clean up on error to prevent partial initialization
      try {
        _peerTracker?.dispose().catchError((e) => print('⚠️ Cleanup: peer tracker error: $e'));
        _p2pManager?.dispose();
        _webrtcService?.dispose().catchError((e) => print('⚠️ Cleanup: webrtc error: $e'));
        _hubService?.dispose();
      } catch (cleanupError) {
        print('⚠️ Content P2P: Cleanup error: $cleanupError');
      }
      
      _peerTracker = null;
      _p2pManager = null;
      _webrtcService = null;
      _hubService = null;
      
      // Continue without P2P (UI will show 0 peers)
    }
  }

  @override
  void dispose() {
    print('🧹 Video Player: Disposing...');
    
    _videoPlayerController.removeListener(_onVideoTick);
    _videoPlayerController.removeListener(_onVideoPositionChanged); // NEW
    _videoPlayerController.dispose();
    _chewieController?.dispose();
    
    // Dispose P2P services (fire and forget for async ones)
    print('🧹 Video Player: Disposing P2P services...');
    
    // Leave video group before disposing
    if (_hubService != null && _hubService!.isConnected && widget.videoId.isNotEmpty && _userId != null) {
      print('🚪 Video Player: Leaving video group...');
      _hubService!.leaveVideo(widget.videoId, _userId!).catchError((e) => print('⚠️ LeaveVideo error: $e'));
    }
    
    _peerTracker?.dispose().catchError((e) => print('⚠️ Peer tracker dispose error: $e'));
    _p2pManager?.dispose();
    _webrtcService?.dispose().catchError((e) => print('⚠️ WebRTC dispose error: $e'));
    
    // DON'T dispose the singleton hub service - it's shared across all videos
    // _hubService?.dispose();  ← Commented out to keep connection alive
    
    print('✅ Video Player: P2P services disposed');
    
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    
    print('✅ Video Player: Dispose complete');
    super.dispose();
  }

  

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.7),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          // P2P Status indicator - ALWAYS SHOW when enabled
          if (_p2pEnabled)
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    // RED if initialized, ORANGE if not, BLUE if peers connected
                    color: _peerCount > 0 
                        ? const Color(0xFF6B73FF).withOpacity(0.3)
                        : (_p2pInitialized 
                            ? Colors.red.withOpacity(0.3)
                            : Colors.orange.withOpacity(0.3)),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _peerCount > 0
                          ? const Color(0xFF6B73FF).withOpacity(0.5)
                          : (_p2pInitialized
                              ? Colors.red.withOpacity(0.5)
                              : Colors.orange.withOpacity(0.5)),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people,
                        color: _peerCount > 0 ? const Color(0xFF6B73FF) : Colors.grey,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '$_peerCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      // Show status for debugging
                      Text(
                        _p2pStatus,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 8,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      if (_p2pRatio > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${_p2pRatio.toStringAsFixed(1)}%',
                          style: const TextStyle(
                            color: Color(0xFF6B73FF),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: Colors.white),
            onPressed: () {
              // Show more options
            },
          ),
          IconButton(
            icon: Icon(
              _subtitlesEnabled ? Icons.closed_caption : Icons.closed_caption_off,
              color: _availableSubtitles.isNotEmpty ? Colors.white : Colors.white24,
            ),
            onPressed: _availableSubtitles.isEmpty
                ? null
                : () {
                    showModalBottomSheet(
                      context: context,
                      backgroundColor: Colors.black.withValues(alpha: 0.9),
                      builder: (context) {
                        return SafeArea(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SwitchListTile(
                                value: _subtitlesEnabled,
                                onChanged: (v) {
                                  setState(() {
                                    _subtitlesEnabled = v;
                                  });
                                  if (v && _selectedSrt == null && _availableSubtitles.isNotEmpty) {
                                    final def = _availableSubtitles.firstWhere((s) => s.isDefault, orElse: () => _availableSubtitles.first);
                                    _selectSubtitle(def);
                                  }
                                  _onVideoTick();
                                  Navigator.pop(context);
                                },
                                activeColor: const Color(0xFF6B73FF),
                                title: const Text('Subtitles', style: TextStyle(color: Colors.white)),
                              ),
                              const Divider(color: Colors.white12),
                              ..._availableSubtitles.map((s) => ListTile(
                                    leading: Icon(
                                      _selectedSubtitleMeta?.id == s.id ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                      color: Colors.white,
                                    ),
                                    title: Text(
                                      s.languageName.isNotEmpty ? s.languageName : s.language.toUpperCase(),
                                      style: const TextStyle(color: Colors.white),
                                    ),
                                    onTap: () async {
                                      await _selectSubtitle(s);
                                      if (mounted) Navigator.pop(context);
                                    },
                                  )),
                              const SizedBox(height: 8),
                            ],
                          ),
                        );
                      },
                    );
                  },
          ),
        ],
      ),
      body: Stack(
        children: [
          Center(
        child: _isLoading
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    color: Color(0xFF6B73FF),
                  ),
                  SizedBox(height: 16),
                  Text(
                    'Loading video...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                    ),
                  ),
                ],
              )
            : _error != null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 64,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Error loading video',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton.icon(
                        onPressed: () {
                          setState(() {
                            _isLoading = true;
                            _error = null;
                          });
                          _initializePlayer();
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6B73FF),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  )
                : _chewieController != null
                    ? (_subtitlesEnabled && _subtitleController != null
                        ? SubtitleWrapper(
                            videoPlayerController: _videoPlayerController,
                            subtitleController: _subtitleController!,
                            subtitleStyle: const SubtitleStyle(
                              textColor: Colors.white,
                              fontSize: 18,
                              hasBorder: true,
                              position: SubtitlePosition(bottom: 40),
                            ),
                            videoChild: Chewie(controller: _chewieController!),
                          )
                        : Chewie(controller: _chewieController!))
                    : const SizedBox.shrink(),
          ),
          
          // NEW: Skip Intro Button
          if (_showSkipIntroButton && !_isLoading && _error == null)
            Positioned(
              bottom: 80,
              right: 16,
              child: ElevatedButton.icon(
                onPressed: _skipIntro,
                icon: const Icon(Icons.fast_forward, size: 18),
                label: const Text('Skip Intro'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black.withOpacity(0.7),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ),
          
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  if (_isDownloading)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                      child: Text('$_downloadProgress%', style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ),
                  IconButton(
                    icon: Icon(
                      _isDownloaded ? Icons.download_done : Icons.download,
                      color: Colors.white,
                    ),
                    tooltip: _isDownloaded ? 'Downloaded' : 'Download for offline',
                    onPressed: _isDownloading
                        ? null
                        : () async {
                            try {
                              setState(() {
                                _isDownloading = true;
                                _downloadProgress = 0;
                              });
                              await OfflineMediaService().download(
                                id: widget.videoId,
                                title: widget.title,
                                sourceUrl: widget.videoUrl,
                                thumbnailUrl: '',
                                onProgress: (r, t) {
                                  final p = t > 0 ? ((r / t) * 100).round() : 0;
                                  setState(() => _downloadProgress = p.clamp(0, 100));
                                },
                              );
                              try {
                                final subtitleService = SubtitleApiService();
                                final metas = await subtitleService.getSubtitlesByVideoId(widget.videoId);
                                if (metas.isNotEmpty) {
                                  final def = metas.firstWhere((s) => s.isDefault, orElse: () => metas.first);
                                  final raw = await subtitleService.downloadSubtitle(def.id);
                                  await OfflineMediaService().saveSubtitle(id: widget.videoId, format: def.format, content: raw);
                                }
                              } catch (_) {}
                              setState(() {
                                _isDownloading = false;
                                _isDownloaded = true;
                              });
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Saved for offline'),
                                    backgroundColor: Color(0xFF6B73FF),
                                  ),
                                );
                              }
                            } catch (e) {
                              setState(() {
                                _isDownloading = false;
                              });
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Download failed: $e'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
          // Removed custom overlay; SubtitleWrapper handles rendering
          // P2P Status overlay (bottom-left)
        if (_p2pEnabled && !_isLoading && _error == null)
            Positioned(
              bottom: 80,
              left: 16,
              child: GestureDetector(
                onTap: () {
                  // FORCE SYNC DEBUG ACTION
                  if (_peerTracker != null) {
                    print('🔧 DEBUG: Manually triggering chunk advertisement');
                    _peerTracker!.advertiseChunksToAllPeers();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Broadcasting chunks...'), duration: Duration(milliseconds: 500)),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF6B73FF).withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _peerCount > 0 ? Colors.green : Colors.grey,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'P2P',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                        '$_peerCount found • $_connectedPeerCount connected\n${_p2pRatio.toStringAsFixed(1)}% saved\nDebug: $_p2pStatus\nMode: ${_p2pManager?.localUrl != null ? 'P2P Proxy' : 'Remote'}',
                        style: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
