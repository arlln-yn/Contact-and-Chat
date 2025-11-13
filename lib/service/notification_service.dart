import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// Handle background messages (must be top-level function)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print('Background message: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _fcm = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  
  bool _isInitialized = false; // CRITICAL: Track initialization status

  // Initialize notifications
  Future<void> initialize(BuildContext context) async {
    // Prevent re-initialization
    if (_isInitialized) {
      print('NotificationService already initialized');
      return;
    }

    try {
      print('Initializing NotificationService...');

      // Request permissions
      final settings = await _fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      print('FCM Permission status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus != AuthorizationStatus.authorized &&
          settings.authorizationStatus != AuthorizationStatus.provisional) {
        print('User declined permissions');
        return;
      }

      // Initialize local notifications
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestSoundPermission: true,
        requestBadgePermission: true,
        requestAlertPermission: true,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _localNotifications.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          _handleNotificationTap(context, response.payload);
        },
      );

      // Create notification channel for Android
      const androidChannel = AndroidNotificationChannel(
        'chat_messages',
        'Chat Messages',
        description: 'Notifications for new chat messages',
        importance: Importance.high,
        sound: RawResourceAndroidNotificationSound('notification'),
      );

      await _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(androidChannel);

      // Set up background message handler
      FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

      // Handle foreground messages
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        print('Received foreground message: ${message.messageId}');
        _showLocalNotification(message);
      });

      // Handle notification tap when app is in background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        print('Notification tapped (background): ${message.messageId}');
        _handleNotificationTap(context, message.data['conversationId']);
      });

      // Check if app was opened from a terminated state
      final initialMessage = await _fcm.getInitialMessage();
      if (initialMessage != null) {
        print('App opened from terminated state: ${initialMessage.messageId}');
        _handleNotificationTap(context, initialMessage.data['conversationId']);
      }

      // Store FCM token (run in background, don't block initialization)
      _storeFCMToken(); // Removed await - runs in background

      // Listen for token refresh
      _fcm.onTokenRefresh.listen(_onTokenRefresh);

      _isInitialized = true;
      print('NotificationService initialized successfully');
      
    } catch (e) {
      print('Error initializing NotificationService: $e');
    }
  }

  // Reset initialization status (call this on logout)
  void reset() {
    _isInitialized = false;
    print('NotificationService reset');
  }

  Future<void> _storeFCMToken() async {
    try {
      // REMOVED the 2-second delay that was blocking everything
      final token = await _fcm.getToken();

      if (token != null) {
        final user = FirebaseAuth.instance.currentUser;
        if (user == null) {
          print('No authenticated user, skipping token storage');
          return;
        }

        print('Storing FCM Token: ${token.substring(0, 20)}...');
        
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .set({
          'fcmTokens': FieldValue.arrayUnion([token]),
          'lastActive': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        
        print('FCM token stored successfully');
      }
    } catch (e) {
      print('Error storing FCM token: $e');
    }
  }

  Future<void> _onTokenRefresh(String token) async {
    print('FCM Token refreshed: ${token.substring(0, 20)}...');
    
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'fcmTokens': FieldValue.arrayUnion([token]),
        'lastActive': FieldValue.serverTimestamp(),
      });
      
      print('Refreshed token stored successfully');
    } catch (e) {
      print('Error updating refreshed token: $e');
    }
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    final data = message.data;

    if (notification == null) return;

    const androidDetails = AndroidNotificationDetails(
      'chat_messages',
      'Chat Messages',
      channelDescription: 'Notifications for new chat messages',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      details,
      payload: data['conversationId'],
    );
  }

  void _handleNotificationTap(BuildContext context, String? conversationId) async {
    if (conversationId == null || conversationId.isEmpty) return;

    try {
      // Fetch conversation details
      final conversationDoc = await FirebaseFirestore.instance
          .collection('conversations')
          .doc(conversationId)
          .get();

      if (!conversationDoc.exists) {
        print('Conversation not found');
        return;
      }

      final conversationData = conversationDoc.data()!;
      final participants = List<String>.from(conversationData['participants'] ?? []);
      final currentUserId = FirebaseAuth.instance.currentUser?.uid;

      if (currentUserId == null) return;

      // Get the other user's ID
      final otherUserId = participants.firstWhere(
        (id) => id != currentUserId,
        orElse: () => '',
      );

      if (otherUserId.isEmpty) return;

      // Fetch other user's details
      final otherUserDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(otherUserId)
          .get();

      if (!otherUserDoc.exists) return;

      final otherUserData = otherUserDoc.data()!;

      // Navigate to chat screen
      Navigator.of(context).pushNamed(
        '/chat',
        arguments: {
          'conversationId': conversationId,
          'otherUserId': otherUserId,
          'otherUserName': otherUserData['username'] ?? 'User',
          'otherUserImage': otherUserData['image_url'] ?? '',
        },
      );
    } catch (e) {
      print('Error handling notification tap: $e');
    }
  }
}