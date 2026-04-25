import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/mqtt_service.dart';

class ChatProvider with ChangeNotifier {
  final MqttService _mqttService = MqttService();

  String? _username;
  bool _isConnected = false;

  // List of discovered users
  final List<User> _users = [];

  // Group chat messages
  final List<Message> _groupMessages = [];

  // 1-to-1 messages mapped by the OTHER user's ID
  final Map<String, List<Message>> _directMessages = {};

  String? get username => _username;
  String get myId => _mqttService.clientId;
  bool get isConnected => _isConnected;
  List<User> get users => List.unmodifiable(_users);
  List<Message> get groupMessages => List.unmodifiable(_groupMessages);

  List<Message> getDirectMessages(String userId) {
    return _directMessages[userId] ?? [];
  }

  ChatProvider() {
    _mqttService.onUserDiscovered = _onUserDiscovered;
    _mqttService.onUserDisconnected = _onUserDisconnected;
    _mqttService.onMessageReceived = _onMessageReceived;
  }

  Future<bool> login(String username) async {
    _username = username;
    final success = await _mqttService.connect(username);
    if (success) {
      _isConnected = true;
      notifyListeners();
      // Ask who is currently online
      _mqttService.requestPresence();
    }
    return success;
  }

  void _onUserDiscovered(User user) {
    if (!_users.contains(user)) {
      _users.add(user);
      notifyListeners();
    }
  }

  void _onUserDisconnected(String userId) {
    _users.removeWhere((u) => u.id == userId);
    notifyListeners();
  }

  void _onMessageReceived(Message msg) {
    if (msg.isGroup) {
      _groupMessages.add(msg);
    } else {
      // It's a direct message sent to me
      // Group it by the sender's ID
      final senderId = msg.senderId;
      if (!_directMessages.containsKey(senderId)) {
        _directMessages[senderId] = [];
      }
      _directMessages[senderId]!.add(msg);
    }
    notifyListeners();
  }

  void sendGroupMessage(String text) {
    if (!_isConnected || _username == null) return;

    // Optimistically add to UI
    final msg = Message(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      senderId: myId,
      senderName: _username!,
      text: text,
      timestamp: DateTime.now(),
      isGroup: true,
    );
    _groupMessages.add(msg);
    notifyListeners();

    _mqttService.sendGroupMessage(text);
  }

  void sendDirectMessage(String targetId, String text) {
    if (!_isConnected || _username == null) return;

    // Optimistically add to UI
    final msg = Message(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      senderId: myId,
      senderName: _username!,
      text: text,
      timestamp: DateTime.now(),
      isGroup: false,
      targetId: targetId,
    );

    if (!_directMessages.containsKey(targetId)) {
      _directMessages[targetId] = [];
    }
    _directMessages[targetId]!.add(msg);
    notifyListeners();

    _mqttService.sendDirectMessage(targetId, text);
  }

  void logout() {
    _mqttService.disconnect();
    _username = null;
    _isConnected = false;
    _users.clear();
    _groupMessages.clear();
    _directMessages.clear();
    notifyListeners();
  }
}
