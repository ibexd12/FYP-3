import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/audio_track_model.dart';
import 'api_service.dart';

class AudioTrackApiService {
  final String baseUrl = ApiService.baseUrl;
  final _secureStorage = const FlutterSecureStorage();

  Future<String?> _getToken() async {
    return await _secureStorage.read(key: 'access_token');
  }

  Future<Map<String, String>> _getHeaders() async {
    final token = await _getToken();
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<List<AudioTrack>> getAudioTracksByVideoId(String videoId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/api/AudioTrack/video/$videoId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final audioTracks = (data['data'] as List<dynamic>)
            .map((json) => AudioTrack.fromJson(json))
            .toList();
        return audioTracks;
      }
      return [];
    } catch (e) {
      print('Error fetching audio tracks: $e');
      return [];
    }
  }

  Future<AudioTrack?> uploadAudioTrack({
    required String videoId,
    required String language,
    required String languageName,
    required String filePath,
    bool isDefault = false,
    int bitrate = 128,
  }) async {
    try {
      final token = await _getToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/api/AudioTrack/upload'),
      );

      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }

      request.fields['VideoId'] = videoId;
      request.fields['Language'] = language;
      request.fields['LanguageName'] = languageName;
      request.fields['IsDefault'] = isDefault.toString();
      request.fields['Bitrate'] = bitrate.toString();

      request.files.add(await http.MultipartFile.fromPath(
        'AudioFile',
        filePath,
      ));

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return AudioTrack.fromJson(data['data']);
      }
      return null;
    } catch (e) {
      print('Error uploading audio track: $e');
      return null;
    }
  }

  Future<bool> deleteAudioTrack(String audioTrackId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse('$baseUrl/api/AudioTrack/$audioTrackId'),
        headers: headers,
      );

      return response.statusCode == 200;
    } catch (e) {
      print('Error deleting audio track: $e');
      return false;
    }
  }
}
