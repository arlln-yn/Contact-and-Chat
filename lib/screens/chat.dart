import 'dart:async';
import 'package:chat_app/widgets/chat_messages.dart';
import 'package:chat_app/widgets/new_messages.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.otherUserId,
    required this.otherUserName,
    this.otherUserImage,
  });

  final String conversationId;
  final String otherUserId;
  final String otherUserName;
  final String? otherUserImage;

  @override
  State<StatefulWidget> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  StreamSubscription? _messageReadSubscription;
  bool _isScreenActive = true;
  Timer? _markAsReadTimer;
  final Set<String> _pendingMarkAsRead = {};
  bool _isMarking = false;

  void setupPushNotifications() async {
    final fcm = FirebaseMessaging.instance;
    await fcm.requestPermission();
    fcm.subscribeToTopic('chat_${widget.conversationId}');
  }

  Future<void> _markMessagesAsReadDebounced(Set<String> messageIds) async {
    // Add to pending set
    _pendingMarkAsRead.addAll(messageIds);
    
    // Cancel existing timer
    _markAsReadTimer?.cancel();
    
    // Set new timer to batch mark operations
    _markAsReadTimer = Timer(const Duration(milliseconds: 300), () {
      _executeMark();
    });
  }

  Future<void> _executeMark() async {
    // Only mark if screen is active, not already marking, and has pending messages
    if (!_isScreenActive || !mounted || _isMarking || _pendingMarkAsRead.isEmpty) {
      return;
    }

    _isMarking = true;
    final messagesToMark = Set<String>.from(_pendingMarkAsRead);
    _pendingMarkAsRead.clear();

    try {
      final batch = FirebaseFirestore.instance.batch();
      
      for (var messageId in messagesToMark) {
        final docRef = FirebaseFirestore.instance
            .collection('conversations')
            .doc(widget.conversationId)
            .collection('messages')
            .doc(messageId);
        
        batch.update(docRef, {'read': true});
      }

      await batch.commit();

    } catch (e) {
      // Re-add failed messages to retry
      _pendingMarkAsRead.addAll(messagesToMark);
    } finally {
      _isMarking = false;
    }
  }

  void _setupMessageReadListener() {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;

    _messageReadSubscription = FirebaseFirestore.instance
        .collection('conversations')
        .doc(widget.conversationId)
        .collection('messages')
        .where('userId', isNotEqualTo: currentUserId)
        .where('read', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      // Only process if screen is active
      if (!_isScreenActive || !mounted) return;

      if (snapshot.docs.isEmpty) return;

      // Collect message IDs that need to be marked
      final messageIds = snapshot.docs
          .where((doc) {
            final data = doc.data();
            return data['userId'] != currentUserId;
          })
          .map((doc) => doc.id)
          .toSet();

      if (messageIds.isNotEmpty) {
        // Use debounced marking to batch updates
        _markMessagesAsReadDebounced(messageIds);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    setupPushNotifications();
    
    // Setup listener first (it will handle marking messages as read)
    _setupMessageReadListener();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed) {
      _isScreenActive = true;
      // Trigger any pending marks
      if (_pendingMarkAsRead.isNotEmpty) {
        _executeMark();
      }
    } else if (state == AppLifecycleState.paused || 
               state == AppLifecycleState.inactive) {
      _isScreenActive = false;
      _markAsReadTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _markAsReadTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _messageReadSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            if (widget.otherUserImage != null && widget.otherUserImage!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: CircleAvatar(
                  radius: 18,
                  backgroundImage: NetworkImage(widget.otherUserImage!),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF845EC2),
                  child: Text(
                    widget.otherUserName.isNotEmpty
                        ? widget.otherUserName[0].toUpperCase()
                        : 'U',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Text(
                widget.otherUserName,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ChatMessages(conversationId: widget.conversationId),
          ),
          NewMessages(conversationId: widget.conversationId)
        ],
      ),
    );
  }
}