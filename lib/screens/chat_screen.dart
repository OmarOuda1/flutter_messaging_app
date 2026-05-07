import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';
import '../models/models.dart';

class ChatScreen extends StatefulWidget {
  final bool isGroup;
  final String chatTitle;
  final String? targetUserId;

  const ChatScreen({
    Key? key,
    required this.isGroup,
    required this.chatTitle,
    this.targetUserId,
  }) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();

  void _sendMessage(ChatProvider provider) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    if (widget.isGroup) {
      await provider.sendGroupMessage(text);
    } else {
      if (widget.targetUserId != null) {
        await provider.sendDirectMessage(widget.targetUserId!, text);
      }
    }

    _messageController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.chatTitle),
      ),
      body: Consumer<ChatProvider>(
        builder: (context, provider, child) {
          List<Message> messages = [];
          if (widget.isGroup) {
            messages = provider.groupMessages;
          } else if (widget.targetUserId != null) {
            messages = provider.getDirectMessages(widget.targetUserId!);
          }

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == provider.myId;

                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: isMe
                            ? Theme.of(context).primaryColor
                            : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!isMe && widget.isGroup)
                              Text(
                                msg.senderName,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                              ),
                            Text(
                              msg.text,
                              style: TextStyle(
                                color: isMe
                                  ? Theme.of(context).colorScheme.onPrimary
                                  : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                color: Theme.of(context).colorScheme.surfaceContainer,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        decoration: const InputDecoration(
                          hintText: 'Type a message...',
                          border: InputBorder.none,
                        ),
                        onSubmitted: (_) => _sendMessage(provider),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.send, color: Theme.of(context).primaryColor),
                      onPressed: () => _sendMessage(provider),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
