import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import '../../data/services/offline_media_service.dart';
import 'package:subtitle_wrapper_package/subtitle_wrapper_package.dart';

class OfflineVideoPlayerScreen extends StatefulWidget {
  final String videoId;
  final String title;
  final String localPath;

  const OfflineVideoPlayerScreen({super.key, required this.videoId, required this.title, required this.localPath});

  @override
  State<OfflineVideoPlayerScreen> createState() => _OfflineVideoPlayerScreenState();
}

class _OfflineVideoPlayerScreenState extends State<OfflineVideoPlayerScreen> {
  late VideoPlayerController _controller;
  ChewieController? _chewie;
  bool _isLoading = true;
  String? _error;
  SubtitleController? _subtitleController;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final f = File(widget.localPath);
      if (!await f.exists()) {
        setState(() {
          _error = 'File not found';
          _isLoading = false;
        });
        return;
      }
      _controller = VideoPlayerController.file(f);
      await _controller.initialize();
      final last = await OfflineMediaService().getLastPosition(widget.videoId);
      if (last > Duration.zero) {
        await _controller.seekTo(last);
      }
      _chewie = ChewieController(
        videoPlayerController: _controller,
        autoPlay: true,
        looping: false,
        aspectRatio: _controller.value.aspectRatio,
        showControls: true,
      );
      try {
        final meta = await OfflineMediaService().getById(widget.videoId);
        if (meta != null && meta.subtitlePath != null && meta.subtitlePath!.isNotEmpty) {
          final sfile = File(meta.subtitlePath!);
          if (await sfile.exists()) {
            final raw = await sfile.readAsString();
            final isVtt = (meta.subtitleFormat?.toLowerCase() == 'vtt') || raw.trim().toUpperCase().startsWith('WEBVTT');
            _subtitleController = SubtitleController(
              subtitleUrl: '',
              subtitlesContent: raw,
              subtitleType: isVtt ? SubtitleType.webvtt : SubtitleType.srt,
              showSubtitles: true,
            );
          }
        }
      } catch (_) {}
      setState(() => _isLoading = false);
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    OfflineMediaService().setLastPosition(widget.videoId, _controller.value.position);
    _controller.dispose();
    _chewie?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: Text(widget.title, style: const TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: _isLoading
            ? const CircularProgressIndicator(color: Color(0xFF6B73FF))
            : (_error != null)
                ? Text(_error!, style: const TextStyle(color: Colors.white))
                : (_chewie != null
                    ? (_subtitleController != null
                        ? SubtitleWrapper(
                            videoPlayerController: _controller,
                            subtitleController: _subtitleController!,
                            subtitleStyle: const SubtitleStyle(
                              textColor: Colors.white,
                              fontSize: 18,
                              hasBorder: true,
                              position: SubtitlePosition(bottom: 40),
                            ),
                            videoChild: Chewie(controller: _chewie!),
                          )
                        : Chewie(controller: _chewie!))
                    : const SizedBox.shrink()),
      ),
    );
  }
}
