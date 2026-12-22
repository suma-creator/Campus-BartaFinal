
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'push_notification_service.dart';

class AppUser {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? status;
  final String? loginId;
  final String? departmentId;
  final String? batch;
  final String? section;
  final int? currentSemester;
  final bool mustChangePassword;

  AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.status,
    this.loginId,
    this.departmentId,
    this.batch,
    this.section,
    this.currentSemester,
    this.mustChangePassword = false,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'].toString(),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? 'student',
      status: json['status']?.toString(),
      loginId: json['loginId']?.toString() ??
          json['login_id']?.toString(),
      departmentId: json['departmentId']?.toString() ??
          json['department_id']?.toString(),
      batch: json['batch']?.toString(),
      section: json['section']?.toString(),
      currentSemester: int.tryParse(
        (json['currentSemester'] ??
                json['current_semester'] ??
                '')
            .toString(),
      ),
      mustChangePassword:
          json['mustChangePassword'] == true ||
              json['must_change_password'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'status': status,
        'loginId': loginId,
        'departmentId': departmentId,
        'batch': batch,
        'section': section,
        'currentSemester': currentSemester,
        'mustChangePassword': mustChangePassword,
      };
}

class AuthServiceException implements Exception {
  final String message;
  final int? statusCode;

  AuthServiceException(
    this.message, {
    this.statusCode,
  });

  @override
  String toString() => message;
}

class AuthService {
  static final _supabase = Supabase.instance.client;

  // Render's free service may sleep between visits. Poll its public health
  // endpoint before sending credentials so a cold start is never reported as
  // an incorrect password.
  static Future<void> _waitForBackend() async {
    final healthUrl = baseUrl.replaceFirst(RegExp(r'/api/?  static Future<AppUser> login(
    String identifier,
    String password,
  ) async {
    try {
      await _waitForBackend();

      http.Response response;
      for (var attempt = 0; ; attempt++) {
        response = await http
            .post(
              Uri.parse('$baseUrl/auth/login'),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode({
                'identifier': identifier.trim(),
                'password': password,
              }),
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode < 500 ||
            attempt >= 1 ||
            ![502, 503, 504].contains(response.statusCode)) {
          break;
        }
        await Future<void>.delayed(const Duration(seconds: 2));
        await _waitForBackend();
      }

      dynamic data;

      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = null;
      }

      if (response.statusCode != 200) {
        final message = data is Map
            ? (data['error'] ?? data['message'])?.toString()
            : null;

        if ([502, 503, 504].contains(response.statusCode) ||
            response.statusCode >= 500) {
          throw AuthServiceException(
            'Campus Barta server is temporarily unavailable. Your password has not been rejected. Please try again shortly.',
            statusCode: response.statusCode,
          );
        }

        throw AuthServiceException(
          message ?? (response.statusCode == 401
              ? 'Invalid Login ID, Email or Password.'
              : 'Could not sign in. Please check your details and try again.'),
          statusCode: response.statusCode,
        );
      }

      if (data is! Map ||
          data['refresh_token'] == null ||
          data['refresh_token'].toString().isEmpty) {
        throw AuthServiceException(
          'Invalid authentication response from server.',
        );
      }

      // Establish Supabase session using backend refresh token.
      final authResponse = await _supabase.auth.setSession(
        data['refresh_token'].toString(),
      );

      final session = authResponse.session;

      if (session == null) {
        throw AuthServiceException(
          'Could not establish your login session.',
        );
      }

      try {
        return await _fetchProfile(session.accessToken);
      } on AuthServiceException catch (profileError) {
        if (profileError.statusCode != 401 && profileError.statusCode != 403) rethrow;
        final response = await http.get(
          Uri.parse('$baseUrl/auth/invitation'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer ${session.accessToken}',
          },
        ).timeout(const Duration(seconds: 60));
        if (response.statusCode != 200) rethrow;
        final data = jsonDecode(response.body);
        if (data is! Map || data['user'] is! Map) rethrow;
        return AppUser.fromJson(Map<String, dynamic>.from(data['user'] as Map));
      }
    } on AuthException catch (e) {
      throw AuthServiceException(e.message);
    } on AuthServiceException {
      rethrow;
    } catch (e) {
      print('LOGIN ERROR: $e');

      throw AuthServiceException(
        'Cannot connect to the server. Check your internet connection.',
      );
    }
  }

  // Fetch the verified application profile from the backend.
  static Future<AppUser> _fetchProfile(
    String accessToken,
  ) async {
    final http.Response response;

    try {
      response = await http
          .get(
            Uri.parse('$baseUrl/auth/me'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 60));
    } catch (e) {
      print('PROFILE ERROR: $e');

      throw AuthServiceException(
        'Cannot reach Campus Barta server. Please try again.',
      );
    }

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = null;
    }

    if (response.statusCode != 200) {
      final message = data is Map
          ? (data['error'] ?? data['message'])?.toString()
          : null;

      throw AuthServiceException(
        message ?? 'Unable to load your account profile.',
        statusCode: response.statusCode,
      );
    }

    if (data is! Map || data['user'] is! Map) {
      throw AuthServiceException(
        'Invalid profile response from server.',
      );
    }

    return AppUser.fromJson(
      Map<String, dynamic>.from(data['user'] as Map),
    );
  }

  // Replace the temporary password through the protected backend endpoint.
  static Future<AppUser> changePassword(
    String newPassword,
  ) async {
    final token = await AuthService.token();

    if (token == null) {
      throw AuthServiceException(
        'Your session has expired. Please log in again.',
      );
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/change-password'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'new_password': newPassword,
          }),
        )
        .timeout(const Duration(seconds: 60));

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = null;
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      final message = data is Map
          ? (data['error'] ?? data['message'])?.toString()
          : null;

      throw AuthServiceException(
        message ?? 'Could not change password.',
        statusCode: response.statusCode,
      );
    }

    return _fetchProfile(token);
  }

  // Set a password from a verified invitation link and activate the account.
  static Future<AppUser> completeInvitation(String newPassword) async {
    final token = await AuthService.token();
    if (token == null) {
      throw AuthServiceException('Your invitation session has expired. Open the email link again.');
    }
    final response = await http.post(
      Uri.parse('$baseUrl/auth/complete-invitation'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'new_password': newPassword}),
    ).timeout(const Duration(seconds: 60));
    dynamic data;
    try { data = jsonDecode(response.body); } catch (_) { data = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = data is Map ? (data['error'] ?? data['message'])?.toString() : null;
      throw AuthServiceException(message ?? 'Could not complete the invitation.', statusCode: response.statusCode);
    }
    return _fetchProfile(token);
  }

  // Restore the existing Supabase session after an app restart.
  static Future<AppUser?> savedUser() async {
    final session = _supabase.auth.currentSession;

    if (session == null) {
      return null;
    }

    try {
      return await _fetchProfile(session.accessToken);
    } on AuthServiceException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        // A verified Supabase invitation session is valid, but the account
        // remains "invited" until the user chooses a password.
        try {
          final response = await http.get(
            Uri.parse('$baseUrl/auth/invitation'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer ${session.accessToken}',
            },
          ).timeout(const Duration(seconds: 60));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            if (data is Map && data['user'] is Map) {
              return AppUser.fromJson(
                Map<String, dynamic>.from(data['user'] as Map),
              );
            }
            throw AuthServiceException(
              'Invalid invitation profile response from server.',
            );
          }

          if (response.statusCode >= 500) {
            throw AuthServiceException(
              'Cannot reach Campus Barta server. Please try again.',
              statusCode: response.statusCode,
            );
          }
        } on AuthServiceException {
          rethrow;
        } catch (_) {
          throw AuthServiceException(
            'Could not verify your invitation session. Please try again.',
          );
        }

        await logout();
        return null;
      }

      if (e.statusCode == 404) {
        await logout();
        return null;
      }

      // Keep the session if the server is temporarily unavailable.
      rethrow;
    }
  }

  // Return the current Supabase access token for API requests.
  static Future<String?> token() async {
    return _supabase.auth.currentSession?.accessToken;
  }

  // Sign out from Supabase.
  static Future<void> logout() async {
    await PushNotificationService.unregisterCurrentToken();
    await _supabase.auth.signOut();
  }

  // Request password recovery using a Login ID or registered email.
  static Future<void> sendPasswordResetEmail(
    String identifier,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/forgot-password'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'identifier': identifier.trim(),
            }),
          )
          .timeout(const Duration(seconds: 60));

      dynamic data;
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = null;
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        final message = data is Map
            ? (data['error'] ?? data['message'])?.toString()
            : null;
        throw AuthServiceException(
          message ?? 'Could not request password recovery.',
          statusCode: response.statusCode,
        );
      }
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw AuthServiceException(
        'Could not send the recovery request. '
        'Check your connection and try again.',
      );
    }
  }

  // Public self-registration is disabled.
  static Future<String> register(
    String name,
    String email,
    String password,
  ) async {
    throw AuthServiceException(
      'Public registration is disabled. '
      'Please contact the university administrator for an account.',
    );
  }
}
), '') + '/health';
    Object? lastError;
    for (var attempt = 0; attempt < 9; attempt++) {
      try {
        final response = await http
            .get(Uri.parse(healthUrl), headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 7));
        if (response.statusCode < 500 && response.statusCode != 429) return;
        lastError = 'HTTP ${response.statusCode}';
      } catch (error) {
        lastError = error;
      }
      if (attempt < 8) {
        await Future<void>.delayed(
          Duration(seconds: attempt < 3 ? attempt + 1 : 4),
        );
      }
    }
    throw AuthServiceException(
      'Campus Barta server is taking longer than usual to start. Please wait a moment and try again.',
    );
  }

  // Render's free service can sleep between visits. Wake it before
  // submitting credentials so a cold start is never reported as a bad password.
  static Future<void> _waitForBackend() async {
    final healthUrl = baseUrl.replaceFirst(RegExp(r'/api/?$'), '/health');
    for (var attempt = 0; attempt < 9; attempt++) {
      try {
        final response = await http
            .get(Uri.parse(healthUrl), headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 7));
        if (response.statusCode < 500 && response.statusCode != 429) {
          return;
        }
      } catch (_) {
        // Retry while Render starts the sleeping service.
      }
      if (attempt < 8) {
        await Future<void>.delayed(
          Duration(seconds: attempt < 3 ? attempt + 1 : 4),
        );
      }
    }
    throw AuthServiceException(
      'Campus Barta server is taking longer than usual to start. Please wait a moment and try again.',
    );
  }

  // Login using Student ID or Email through Campus Barta Backend.
  static Future<AppUser> login(
    String identifier,
    String password,
  ) async {
    try {
      await _waitForBackend();

      http.Response response;
      for (var attempt = 0; ; attempt++) {
        response = await http
            .post(
              Uri.parse('$baseUrl/auth/login'),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode({
                'identifier': identifier.trim(),
                'password': password,
              }),
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode < 500 ||
            attempt >= 1 ||
            ![502, 503, 504].contains(response.statusCode)) {
          break;
        }
        await Future<void>.delayed(const Duration(seconds: 2));
        await _waitForBackend();
      }

      dynamic data;
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = null;
      }

      if (response.statusCode != 200) {
        final message = data is Map
            ? (data['error'] ?? data['message'])?.toString()
            : null;

        if (response.statusCode >= 500 ||
            [502, 503, 504].contains(response.statusCode)) {
          throw AuthServiceException(
            'Campus Barta server is temporarily unavailable. Your password has not been rejected. Please try again shortly.',
            statusCode: response.statusCode,
          );
        }

        throw AuthServiceException(
          message ?? (response.statusCode == 401
              ? 'Invalid Login ID, Email or Password.'
              : 'Could not sign in. Please check your details and try again.'),
          statusCode: response.statusCode,
        );
      }

      if (data is! Map ||
          data['refresh_token'] == null ||
          data['refresh_token'].toString().isEmpty) {
        throw AuthServiceException(
          'Invalid authentication response from server.',
        );
      }

      final authResponse = await _supabase.auth.setSession(
        data['refresh_token'].toString(),
      );
      final session = authResponse.session;

      if (session == null) {
        throw AuthServiceException(
          'Could not establish your login session.',
        );
      }

      try {
        return await _fetchProfile(session.accessToken);
      } on AuthServiceException catch (profileError) {
        if (profileError.statusCode != 401 &&
            profileError.statusCode != 403) {
          rethrow;
        }
        final invitationResponse = await http.get(
          Uri.parse('$baseUrl/auth/invitation'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer ${session.accessToken}',
          },
        ).timeout(const Duration(seconds: 60));
        if (invitationResponse.statusCode != 200) rethrow;
        final invitationData = jsonDecode(invitationResponse.body);
        if (invitationData is! Map || invitationData['user'] is! Map) {
          rethrow;
        }
        return AppUser.fromJson(
          Map<String, dynamic>.from(invitationData['user'] as Map),
        );
      }
    } on AuthException catch (e) {
      throw AuthServiceException(e.message);
    } on AuthServiceException {
      rethrow;
    } catch (e) {
      print('LOGIN ERROR: $e');
      throw AuthServiceException(
        'Cannot connect to the server. Check your internet connection.',
      );
    }
  }

  // Fetch the verified application profile from the backend.
  static Future<AppUser> _fetchProfile(
    String accessToken,
  ) async {
    final http.Response response;

    try {
      response = await http
          .get(
            Uri.parse('$baseUrl/auth/me'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
          )
          .timeout(const Duration(seconds: 60));
    } catch (e) {
      print('PROFILE ERROR: $e');

      throw AuthServiceException(
        'Cannot reach Campus Barta server. Please try again.',
      );
    }

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = null;
    }

    if (response.statusCode != 200) {
      final message = data is Map
          ? (data['error'] ?? data['message'])?.toString()
          : null;

      throw AuthServiceException(
        message ?? 'Unable to load your account profile.',
        statusCode: response.statusCode,
      );
    }

    if (data is! Map || data['user'] is! Map) {
      throw AuthServiceException(
        'Invalid profile response from server.',
      );
    }

    return AppUser.fromJson(
      Map<String, dynamic>.from(data['user'] as Map),
    );
  }

  // Replace the temporary password through the protected backend endpoint.
  static Future<AppUser> changePassword(
    String newPassword,
  ) async {
    final token = await AuthService.token();

    if (token == null) {
      throw AuthServiceException(
        'Your session has expired. Please log in again.',
      );
    }

    final response = await http
        .post(
          Uri.parse('$baseUrl/auth/change-password'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'new_password': newPassword,
          }),
        )
        .timeout(const Duration(seconds: 60));

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      data = null;
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      final message = data is Map
          ? (data['error'] ?? data['message'])?.toString()
          : null;

      throw AuthServiceException(
        message ?? 'Could not change password.',
        statusCode: response.statusCode,
      );
    }

    return _fetchProfile(token);
  }

  // Set a password from a verified invitation link and activate the account.
  static Future<AppUser> completeInvitation(String newPassword) async {
    final token = await AuthService.token();
    if (token == null) {
      throw AuthServiceException('Your invitation session has expired. Open the email link again.');
    }
    final response = await http.post(
      Uri.parse('$baseUrl/auth/complete-invitation'),
      headers: {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'new_password': newPassword}),
    ).timeout(const Duration(seconds: 60));
    dynamic data;
    try { data = jsonDecode(response.body); } catch (_) { data = null; }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = data is Map ? (data['error'] ?? data['message'])?.toString() : null;
      throw AuthServiceException(message ?? 'Could not complete the invitation.', statusCode: response.statusCode);
    }
    return _fetchProfile(token);
  }

  // Restore the existing Supabase session after an app restart.
  static Future<AppUser?> savedUser() async {
    final session = _supabase.auth.currentSession;

    if (session == null) {
      return null;
    }

    try {
      return await _fetchProfile(session.accessToken);
    } on AuthServiceException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        // A verified Supabase invitation session is valid, but the account
        // remains "invited" until the user chooses a password.
        try {
          final response = await http.get(
            Uri.parse('$baseUrl/auth/invitation'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer ${session.accessToken}',
            },
          ).timeout(const Duration(seconds: 60));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            if (data is Map && data['user'] is Map) {
              return AppUser.fromJson(
                Map<String, dynamic>.from(data['user'] as Map),
              );
            }
            throw AuthServiceException(
              'Invalid invitation profile response from server.',
            );
          }

          if (response.statusCode >= 500) {
            throw AuthServiceException(
              'Cannot reach Campus Barta server. Please try again.',
              statusCode: response.statusCode,
            );
          }
        } on AuthServiceException {
          rethrow;
        } catch (_) {
          throw AuthServiceException(
            'Could not verify your invitation session. Please try again.',
          );
        }

        await logout();
        return null;
      }

      if (e.statusCode == 404) {
        await logout();
        return null;
      }

      // Keep the session if the server is temporarily unavailable.
      rethrow;
    }
  }

  // Return the current Supabase access token for API requests.
  static Future<String?> token() async {
    return _supabase.auth.currentSession?.accessToken;
  }

  // Sign out from Supabase.
  static Future<void> logout() async {
    await PushNotificationService.unregisterCurrentToken();
    await _supabase.auth.signOut();
  }

  // Request password recovery using a Login ID or registered email.
  static Future<void> sendPasswordResetEmail(
    String identifier,
  ) async {
    try {
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/forgot-password'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'identifier': identifier.trim(),
            }),
          )
          .timeout(const Duration(seconds: 60));

      dynamic data;
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = null;
      }

      if (response.statusCode < 200 ||
          response.statusCode >= 300) {
        final message = data is Map
            ? (data['error'] ?? data['message'])?.toString()
            : null;
        throw AuthServiceException(
          message ?? 'Could not request password recovery.',
          statusCode: response.statusCode,
        );
      }
    } on AuthServiceException {
      rethrow;
    } catch (_) {
      throw AuthServiceException(
        'Could not send the recovery request. '
        'Check your connection and try again.',
      );
    }
  }

  // Public self-registration is disabled.
  static Future<String> register(
    String name,
    String email,
    String password,
  ) async {
    throw AuthServiceException(
      'Public registration is disabled. '
      'Please contact the university administrator for an account.',
    );
  }
}
