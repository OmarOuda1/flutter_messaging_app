import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import '../models/models.dart';

class ChatProvider with ChangeNotifier {
  String? _username;
  String? _myId;
  bool _isConnected = false;

  // List of all registered users locally
  List<User> _users = [];

  // Group chat messages
  List<Message> _groupMessages = [];

  // All direct messages. We filter them based on the current user.
  List<Message> _allDirectMessages = [];

  String? get username => _username;
  String? get myId => _myId;
  bool get isConnected => _isConnected;

  // Exclude current user from the list
  List<User> get users => _users.where((u) => u.id != _myId).toList();
  List<Message> get groupMessages => List.unmodifiable(_groupMessages);

  List<Message> getDirectMessages(String otherUserId) {
    if (_myId == null) return [];

    // Return messages where either:
    // - sender is me, target is other
    // - sender is other, target is me
    return _allDirectMessages.where((msg) {
      return (msg.senderId == _myId && msg.targetId == otherUserId) ||
             (msg.senderId == otherUserId && msg.targetId == _myId);
    }).toList();
  }

  Future<void> init() async {
    await _loadData();
  }

  Future<bool> login(String username) async {
    await _loadData();

    // Check if user already exists
    User? existingUser;
    try {
      existingUser = _users.firstWhere((u) => u.name == username);
    } catch (e) {
      existingUser = null;
    }

    if (existingUser != null) {
      _myId = existingUser.id;
    } else {
      // Create new user
      _myId = const Uuid().v4();
      final newUser = User(id: _myId!, name: username);
      _users.add(newUser);
      await _saveUsers();
    }

    _username = username;
    _isConnected = true;
    notifyListeners();
    return true;
  }

  Future<void> sendGroupMessage(String text) async {
    if (!_isConnected || _username == null || _myId == null) return;

    final msg = Message(
      id: const Uuid().v4(),
      senderId: _myId!,
      senderName: _username!,
      text: text,
      timestamp: DateTime.now(),
      isGroup: true,
    );
    _groupMessages.add(msg);
    await _saveGroupMessages();
    notifyListeners();
  }

  Future<void> sendDirectMessage(String targetId, String text) async {
    if (!_isConnected || _username == null || _myId == null) return;

    final msg = Message(
      id: const Uuid().v4(),
      senderId: _myId!,
      senderName: _username!,
      text: text,
      timestamp: DateTime.now(),
      isGroup: false,
      targetId: targetId,
    );

    _allDirectMessages.add(msg);
    await _saveDirectMessages();
    notifyListeners();
  }

  void logout() {
    _username = null;
    _myId = null;
    _isConnected = false;
    notifyListeners();
  }

  // --- Local Storage Methods ---

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();

    final usersStr = prefs.getString('users');
    if (usersStr != null) {
      final List<dynamic> jsonList = jsonDecode(usersStr);
      _users = jsonList.map((e) => User.fromJson(e)).toList();
    } else {
      _users = [];
    }

    final groupStr = prefs.getString('group_messages');
    if (groupStr != null) {
      final List<dynamic> jsonList = jsonDecode(groupStr);
      _groupMessages = jsonList.map((e) => Message.fromJson(e)).toList();
    } else {
      _groupMessages = [];
    }

    final directStr = prefs.getString('direct_messages');
    if (directStr != null) {
      final List<dynamic> jsonList = jsonDecode(directStr);
      _allDirectMessages = jsonList.map((e) => Message.fromJson(e)).toList();
    } else {
      _allDirectMessages = [];
    }
  }

  Future<void> _saveUsers() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = _users.map((e) => e.toJson()).toList();
    await prefs.setString('users', jsonEncode(jsonList));
  }

  Future<void> _saveGroupMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = _groupMessages.map((e) => e.toJson()).toList();
    await prefs.setString('group_messages', jsonEncode(jsonList));
  }

  Future<void> _saveDirectMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = _allDirectMessages.map((e) => e.toJson()).toList();
    await prefs.setString('direct_messages', jsonEncode(jsonList));
  }
}
