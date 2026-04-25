import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_browser_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';

class MqttService {
  late MqttClient client;
  final String serverUri = 'wss://broker.emqx.io:8084/mqtt'; // WebSockets MQTT broker
  // final String serverUri = 'wss://test.mosquitto.org:8081';

  final String clientId = const Uuid().v4();
  final String baseTopic = 'vibe_messenger_app/room_1';

  Function(Message)? onMessageReceived;
  Function(User)? onUserDiscovered;
  Function(String)? onUserDisconnected;

  String? _currentUser;

  MqttService() {
    if (kIsWeb) {
      client = MqttBrowserClient('wss://broker.emqx.io', clientId);
      client.port = 8084;
    } else {
      client = MqttServerClient(serverUri, clientId);
      (client as MqttServerClient).useWebSocket = true;
      client.port = 8084;
    }

    client.logging(on: false);
    client.keepAlivePeriod = 20;
    client.onDisconnected = onDisconnected;
    client.onConnected = onConnected;
    client.onSubscribed = onSubscribed;
    client.pongCallback = pong;
  }

  Future<bool> connect(String username) async {
    _currentUser = username;
    final connMess = MqttConnectMessage()
        .withClientIdentifier(clientId)
        .withWillTopic('$baseTopic/presence/$clientId')
        .withWillMessage(jsonEncode({'type': 'offline', 'id': clientId, 'name': username}))
        .withWillRetain()
        .startClean()
        .withWillQos(MqttQos.atLeastOnce);

    client.connectionMessage = connMess;

    try {
      await client.connect();
    } catch (e) {
      print('Exception: $e');
      client.disconnect();
      return false;
    }

    if (client.connectionStatus!.state == MqttConnectionState.connected) {
      print('MQTT connected');
      _subscribeToTopics();
      _announcePresence();
      return true;
    } else {
      print('ERROR: MQTT connection failed - state is ${client.connectionStatus!.state}');
      client.disconnect();
      return false;
    }
  }

  void _subscribeToTopics() {
    // Subscribe to group chat
    client.subscribe('$baseTopic/group', MqttQos.atLeastOnce);

    // Subscribe to 1-to-1 direct messages to THIS client
    client.subscribe('$baseTopic/direct/$clientId', MqttQos.atLeastOnce);

    // Subscribe to presence topics
    client.subscribe('$baseTopic/presence/+', MqttQos.atLeastOnce);

    client.updates!.listen((List<MqttReceivedMessage<MqttMessage?>>? c) {
      final recMess = c![0].payload as MqttPublishMessage;
      final payload = MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

      final topic = c[0].topic;

      try {
        final data = jsonDecode(payload);

        if (topic.startsWith('$baseTopic/presence/')) {
          _handlePresenceMessage(data);
        } else if (topic == '$baseTopic/group' || topic.startsWith('$baseTopic/direct/')) {
          _handleChatMessage(data);
        }
      } catch (e) {
        print('Error parsing message: $e');
      }
    });
  }

  void _announcePresence() {
    if (_currentUser == null) return;

    final payload = jsonEncode({
      'type': 'online',
      'id': clientId,
      'name': _currentUser,
    });

    _publishMessage('$baseTopic/presence/$clientId', payload, retain: true);
  }

  void requestPresence() {
    // Send a message asking others to re-announce themselves
    _publishMessage('$baseTopic/presence/request', jsonEncode({'type': 'request_rollcall'}));
  }

  void _handlePresenceMessage(Map<String, dynamic> data) {
    if (data['type'] == 'online') {
      if (data['id'] != clientId) {
        onUserDiscovered?.call(User(id: data['id'], name: data['name']));
      }
    } else if (data['type'] == 'offline') {
      onUserDisconnected?.call(data['id']);
    } else if (data['type'] == 'request_rollcall') {
      // Someone is asking who is online, re-announce
      _announcePresence();
    }
  }

  void _handleChatMessage(Map<String, dynamic> data) {
    if (data['senderId'] == clientId) return; // Ignore own messages

    final msg = Message.fromJson(data);
    onMessageReceived?.call(msg);
  }

  void sendGroupMessage(String text) {
    if (_currentUser == null) return;

    final msg = Message(
      id: const Uuid().v4(),
      senderId: clientId,
      senderName: _currentUser!,
      text: text,
      timestamp: DateTime.now(),
      isGroup: true,
    );

    _publishMessage('$baseTopic/group', jsonEncode(msg.toJson()));
  }

  void sendDirectMessage(String targetId, String text) {
    if (_currentUser == null) return;

    final msg = Message(
      id: const Uuid().v4(),
      senderId: clientId,
      senderName: _currentUser!,
      text: text,
      timestamp: DateTime.now(),
      isGroup: false,
      targetId: targetId,
    );

    _publishMessage('$baseTopic/direct/$targetId', jsonEncode(msg.toJson()));
  }

  void _publishMessage(String topic, String payload, {bool retain = false}) {
    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);
    client.publishMessage(topic, MqttQos.atLeastOnce, builder.payload!, retain: retain);
  }

  void disconnect() {
    if (_currentUser != null) {
       final payload = jsonEncode({
        'type': 'offline',
        'id': clientId,
        'name': _currentUser,
      });
      _publishMessage('$baseTopic/presence/$clientId', payload, retain: true);
    }
    client.disconnect();
  }

  void onConnected() {
    print('MQTT Connected');
  }

  void onDisconnected() {
    print('MQTT Disconnected');
  }

  void onSubscribed(String topic) {
    print('Subscribed to $topic');
  }

  void pong() {
    print('Ping response received');
  }
}
