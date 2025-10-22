import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiService {
  static final String baseUrl = kIsWeb ? 'http://localhost:8080' : 'http://10.0.2.2:8080';

  static Future<ApiResponse<bool>> login(String uid, String pass) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'Uid': uid, 'Passhash': pass}),
      );
      
      if (response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Invalid credentials');
      }
    } catch (e) {
      if (e.toString().contains('XMLHttpRequest') || e.toString().contains('Connection refused')) {
        return ApiResponse.error('Backend server is not running. Please start the backend server on port 8080.');
      }
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<bool>> signup(String uid, String pass, String uname) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/signup'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'Uid': uid, 'Passhash': pass, 'Uname': uname}),
      );
      
      if (response.statusCode == 201) {
        return ApiResponse.success(true);
      } else {
        // Try to parse error message from response
        try {
          final errorData = jsonDecode(response.body);
          return ApiResponse.error(errorData['error'] ?? 'Signup failed');
        } catch (_) {
          return ApiResponse.error('Signup failed with status ${response.statusCode}');
        }
      }
    } catch (e) {
      if (e.toString().contains('XMLHttpRequest') || e.toString().contains('Connection refused')) {
        return ApiResponse.error('Backend server is not running. Please start the backend server on port 8080.');
      }
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<Map<String, dynamic>>> initialise(String uid, String pass) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/initialiseapp/$uid/$pass'));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return ApiResponse.success(data);
      } else {
        return ApiResponse.error('Failed to load data');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<bool>> approve(int tid) async {
    try {
      final response = await http.post(Uri.parse('$baseUrl/approve/$tid'));
      
      if (response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Failed to approve transaction');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<bool>> createPayment(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/pay'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      
      if (response.statusCode == 201) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Payment failed');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  // Direct payment (immediate transfer)
  static Future<ApiResponse<bool>> directPayment(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/pay-direct'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      
      if (response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        final errorData = jsonDecode(response.body);
        return ApiResponse.error(errorData['error'] ?? 'Direct payment failed');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  // Ledger Management
  static Future<ApiResponse<bool>> createLedger(Map<String, dynamic> body) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/ledgers/create'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      
      if (response.statusCode == 201) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Ledger creation failed');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<bool>> deleteLedger(String ledgerId, String uid) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/ledgers/$ledgerId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'Uid': uid}),
      );
      
      if (response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Ledger deletion failed');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<List<dynamic>>> getUserLedgers(String uid) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/ledgers/$uid'));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse.success(data['ledgers'] ?? []);
      } else {
        return ApiResponse.error('Failed to fetch ledgers');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  // Friends Management
  static Future<ApiResponse<bool>> addFriend(String uid, String friendUid) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/friends/add'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'Uid': uid, 'FriendUid': friendUid}),
      );
      
      if (response.statusCode == 201) {
        return ApiResponse.success(true);
      } else {
        final errorData = jsonDecode(response.body);
        return ApiResponse.error(errorData['error'] ?? 'Failed to add friend');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<bool>> removeFriend(String uid, String friendUid) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/friends/remove'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'Uid': uid, 'FriendUid': friendUid}),
      );
      
      if (response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Failed to remove friend');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<List<dynamic>>> getFriends(String uid) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/friends/$uid'));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse.success(data['friends'] ?? []);
      } else {
        return ApiResponse.error('Failed to fetch friends');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  // Ledger Member Management
  static Future<ApiResponse<bool>> addLedgerMember(String ledgerId, String uid, {String role = 'member', String? requesterId}) async {
    try {
      final body = {
        'Uid': uid,
        'Role': role,
        if (requesterId != null) 'RequesterId': requesterId,
      };
      
      final response = await http.post(
        Uri.parse('$baseUrl/ledgers/$ledgerId/members/add'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      
      if (response.statusCode == 201 || response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        // Try to parse error message from response
        try {
          final errorData = jsonDecode(response.body);
          return ApiResponse.error(errorData['error'] ?? 'Failed to add member');
        } catch (_) {
          return ApiResponse.error('Failed to add member');
        }
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<bool>> removeLedgerMember(String ledgerId, String uid) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/ledgers/$ledgerId/members/remove'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'Uid': uid}),
      );
      
      if (response.statusCode == 200) {
        return ApiResponse.success(true);
      } else {
        return ApiResponse.error('Failed to remove member');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<List<dynamic>>> getLedgerMembers(String ledgerId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/ledgers/$ledgerId/members'));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse.success(data['members'] ?? []);
      } else {
        return ApiResponse.error('Failed to fetch members');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static Future<ApiResponse<List<dynamic>>> getLedgerTransactions(
    String ledgerId, {
    String? approved,
    String? resolved,
    String? fromDate,
    String? toDate,
  }) async {
    try {
      final queryParams = <String, String>{};
      if (approved != null) queryParams['approved'] = approved;
      if (resolved != null) queryParams['resolved'] = resolved;
      if (fromDate != null) queryParams['fromDate'] = fromDate;
      if (toDate != null) queryParams['toDate'] = toDate;

      final uri = Uri.parse('$baseUrl/ledgers/$ledgerId/transactions')
          .replace(queryParameters: queryParams.isEmpty ? null : queryParams);
      
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse.success((data['transactions'] ?? []) as List<dynamic>);
      } else {
        return ApiResponse.error('Failed to fetch ledger transactions');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  static String getLedgerTransactionsExportUrl(
    String ledgerId, {
    String? approved,
    String? resolved,
    String? fromDate,
    String? toDate,
  }) {
    final queryParams = <String, String>{};
    if (approved != null) queryParams['approved'] = approved;
    if (resolved != null) queryParams['resolved'] = resolved;
    if (fromDate != null) queryParams['fromDate'] = fromDate;
    if (toDate != null) queryParams['toDate'] = toDate;

    final uri = Uri.parse('$baseUrl/ledgers/$ledgerId/transactions/export')
        .replace(queryParameters: queryParams.isEmpty ? null : queryParams);
    
    return uri.toString();
  }

  static Future<ApiResponse<List<dynamic>>> getLedgerDebts(String ledgerId) async {
    try {
      final response = await http.get(Uri.parse('$baseUrl/ledgers/$ledgerId/debts'));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return ApiResponse.success((data['debts'] ?? []) as List<dynamic>);
      } else {
        return ApiResponse.error('Failed to fetch ledger debts');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }

  // Settle user's debt in a ledger
  static Future<ApiResponse<Map<String, dynamic>>> settleLedgerDebt({
    required String ledgerId,
    required String userId,
    required double amount,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/ledgers/$ledgerId/settle'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userId': userId,
          'amount': amount,
        }),
      );

      final data = jsonDecode(response.body);

      if (response.statusCode == 200) {
        return ApiResponse.success(data as Map<String, dynamic>);
      } else {
        return ApiResponse.error(data['error'] ?? 'Failed to settle debt');
      }
    } catch (e) {
      return ApiResponse.error('Network error: ${e.toString()}');
    }
  }
}

class ApiResponse<T> {
  final bool isSuccess;
  final T? data;
  final String? error;

  ApiResponse._({required this.isSuccess, this.data, this.error});

  factory ApiResponse.success(T data) {
    return ApiResponse._(isSuccess: true, data: data);
  }

  factory ApiResponse.error(String error) {
    return ApiResponse._(isSuccess: false, error: error);
  }
}