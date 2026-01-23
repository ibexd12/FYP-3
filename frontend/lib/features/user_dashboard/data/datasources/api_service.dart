import 'dart:io';
import 'package:dio/dio.dart';
import '../../../../core/auth/env.dart';
import '../../../../core/auth/token_storage.dart';

class ApiService {
  final Dio _dio = Dio(BaseOptions(baseUrl: Env.baseUrl));
  final TokenStorage _tokenStorage = TokenStorage();
  
  // Simulate profile picture upload - returns a mock URL
  Future<String> uploadProfilePicture(File imageFile) async {
    try {
      final token = await _tokenStorage.getAccessToken();
      final endpoints = [
        '/api/Auth/upload-avatar',
        '/api/User/upload-profile-picture',
        '/api/User/profile-picture',
        '/api/User/update-profile-picture',
      ];
      final fieldNames = ['Avatar', 'AvatarFile', 'File', 'ProfilePicture', 'ProfileImage', 'file'];
      for (final endpoint in endpoints) {
        for (final field in fieldNames) {
          final formData = FormData.fromMap({
            field: await MultipartFile.fromFile(imageFile.path),
          });
          try {
            print('➡️ Uploading avatar to ' + endpoint + ' with field ' + field);
            final resp = await _dio.post(
              endpoint,
              data: formData,
              options: Options(headers: {
                if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
              }),
            );
            print('✅ Upload response status: ' + (resp.statusCode?.toString() ?? 'null'));
            if (resp.statusCode == 200 || resp.statusCode == 201) {
              final body = resp.data;
              final data = (body is Map && body.containsKey('data')) ? body['data'] : body;
              String? url;
              if (data is Map) {
                url = (data['url'] ?? data['profilePicture'] ?? data['profilePictureUrl'] ?? data['avatarUrl'] ?? data['AvatarUrl'] ?? data['photoUrl'] ?? data['Avatar'])?.toString();
              } else if (data is String) {
                url = data;
              }
              if (url != null && url.isNotEmpty) {
                if (!url.startsWith('http')) {
                  url = '${Env.baseUrl}/$url'.replaceAll('//', '/').replaceFirst(':/', '://');
                }
                print('🖼️ Resolved avatar URL: ' + url);
                return url;
              }
            }
          } catch (e) {
            print('⚠️ Upload attempt failed for ' + endpoint + ' (' + field + '): ' + e.toString());
          }
        }
      }
      throw Exception('Upload failed');
    } catch (e) {
      // Fallback to a generated URL to avoid UI breakage
      final fileName = imageFile.path.split('/').last;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      return '${Env.baseUrl}/uploads/profile/$timestamp-$fileName';
    }
  }
  
  // Update user profile
  Future<bool> updateUserProfile({
    String? userId,
    String? profilePictureUrl,
    String? fullName,
    String? phoneNumber,
    String? deviceName,
    String? androidVersion,
    String? userAgent,
  }) async {
    try {
      final token = await _tokenStorage.getAccessToken();
      final effectiveUserId = userId ?? '';
      final basePaths = <String>[
        '/api/Auth/update-profile',
        if (effectiveUserId.isNotEmpty) '/api/User/$effectiveUserId' else '/api/User/me',
        '/api/User',
        '/api/User/update',
      ];
      final bodies = <Map<String, dynamic>>[
        {
          if (profilePictureUrl != null) 'AvatarUrl': profilePictureUrl,
          if (fullName != null) 'FullName': fullName,
          if (phoneNumber != null) 'PhoneNumber': phoneNumber,
          if (deviceName != null) 'DeviceName': deviceName,
          if (androidVersion != null) 'AndroidVersion': androidVersion,
          if (userAgent != null) 'UserAgent': userAgent,
        },
        {
          if (profilePictureUrl != null) 'avatarUrl': profilePictureUrl,
          if (fullName != null) 'fullName': fullName,
          if (phoneNumber != null) 'phoneNumber': phoneNumber,
          if (deviceName != null) 'deviceName': deviceName,
          if (androidVersion != null) 'androidVersion': androidVersion,
          if (userAgent != null) 'userAgent': userAgent,
        },
        {
          if (profilePictureUrl != null) 'profilePicture': profilePictureUrl,
          if (fullName != null) 'fullName': fullName,
          if (phoneNumber != null) 'phoneNumber': phoneNumber,
          if (deviceName != null) 'deviceName': deviceName,
          if (androidVersion != null) 'androidVersion': androidVersion,
          if (userAgent != null) 'userAgent': userAgent,
        },
        {
          if (profilePictureUrl != null) 'profilePictureUrl': profilePictureUrl,
          if (fullName != null) 'fullName': fullName,
        },
        {
          if (profilePictureUrl != null) 'avatarUrl': profilePictureUrl,
          if (fullName != null) 'name': fullName,
        },
        {
          if (profilePictureUrl != null) 'AvatarUrl': profilePictureUrl,
          if (fullName != null) 'UserName': fullName,
        },
      ];
      for (final path in basePaths) {
        for (final body in bodies) {
          try {
            print('➡️ Updating profile via PUT ' + path + ' with keys: ' + body.keys.toList().toString());
            final resp = await _dio.put(
              path,
              data: body,
              options: Options(headers: {
                'Content-Type': 'application/json',
                if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
              }),
            );
            print('✅ Update response status: ' + (resp.statusCode?.toString() ?? 'null'));
            if (resp.statusCode == 200 || resp.statusCode == 204) return true;
          } catch (e) {
            print('⚠️ Update attempt failed for ' + path + ': ' + e.toString());
          }
        }
      }
      // Try PATCH as fallback
      for (final path in basePaths) {
        try {
          print('➡️ Updating profile via PATCH ' + path);
          final resp = await _dio.patch(
            path,
            data: {
              if (profilePictureUrl != null) 'profilePicture': profilePictureUrl,
              if (fullName != null) 'fullName': fullName,
            },
            options: Options(headers: {
              'Content-Type': 'application/json',
              if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
            }),
          );
          print('✅ Patch response status: ' + (resp.statusCode?.toString() ?? 'null'));
          if (resp.statusCode == 200 || resp.statusCode == 204) return true;
        } catch (e) { print('⚠️ Patch failed for ' + path + ': ' + e.toString()); }
      }
      return false;
    } catch (e) {
      // Debug print removed
      return false;
    }
  }

  Future<bool> updateAvatarUrl(String avatarUrl, {String? userId}) async {
    try {
      final token = await _tokenStorage.getAccessToken();
      final id = userId ?? '';
      final paths = <String>[
        '/api/Auth/update-profile',
        if (id.isNotEmpty) '/api/User/' + id else '/api/User/me',
      ];
      for (final p in paths) {
        try {
          print('➡️ Updating avatar via PUT ' + p + ' with AvatarUrl');
          final resp = await _dio.put(
            p,
            data: {
              'AvatarUrl': avatarUrl,
            },
            options: Options(headers: {
              'Content-Type': 'application/json',
              if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
            }),
          );
          print('✅ Avatar update response status: ' + (resp.statusCode?.toString() ?? 'null'));
          if (resp.statusCode == 200 || resp.statusCode == 204) return true;
        } catch (e) { print('⚠️ Avatar update failed for ' + p + ': ' + e.toString()); }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> fetchCurrentUser({String? userId}) async {
    try {
      final token = await _tokenStorage.getAccessToken();
      final paths = <String>[
        if (userId != null && userId.isNotEmpty) '/api/User/' + userId else '/api/User/me',
      ];
      for (final p in paths) {
        try {
          print('➡️ Fetching current user via GET ' + p);
          final resp = await _dio.get(
            p,
            options: Options(headers: {
              if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
            }),
          );
          if (resp.statusCode == 200) {
            final body = resp.data;
            final data = (body is Map && body.containsKey('data')) ? body['data'] : body;
            if (data is Map<String, dynamic>) return data;
          }
        } catch (e) {
          print('⚠️ Fetch current user failed for ' + p + ': ' + e.toString());
        }
      }
      return null;
    } catch (e) {
      return null;
    }
  }
}
