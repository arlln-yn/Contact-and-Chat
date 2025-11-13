import 'package:chat_app/screens/profile.dart';
import 'package:chat_app/widgets/conversation_tile.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _username = '';
  String _imageUrl = '';
  bool _isLoadingUserData = true;
  bool _isSearching = false;
  List<DocumentSnapshot> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _setupFCM();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _setupFCM() async {
    try {
      final fcm = FirebaseMessaging.instance;

      // Request permission
      final settings = await fcm.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        
        // Get and store FCM token
        try {
          // Wait for token to be available
          await Future.delayed(const Duration(seconds: 2));
          
          final token = await fcm.getToken();
        

          if (token != null) {
            final currentUser = FirebaseAuth.instance.currentUser;
            if (currentUser != null) {
              // Store token in Firestore
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUser.uid)
                  .set({
                'fcmTokens': FieldValue.arrayUnion([token]),
                'lastActive': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));

             
            }
          } else {
        
          }
        } catch (tokenError) {
 
        }

        // Listen for token refresh
        fcm.onTokenRefresh.listen((newToken) async {

          final currentUser = FirebaseAuth.instance.currentUser;
          if (currentUser != null) {
            try {
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(currentUser.uid)
                  .set({
                'fcmTokens': FieldValue.arrayUnion([newToken]),
              }, SetOptions(merge: true));
    
            } catch (e) {
       
            }
          }
        });

        // // Handle foreground messages
        // FirebaseMessaging.onMessage.listen((RemoteMessage message) {

        
        // //   // Show a snackbar or local notification
        // //   if (mounted && message.notification != null) {
        // //     ScaffoldMessenger.of(context).showSnackBar(
        // //       SnackBar(
        // //         content: Text(
        // //           '${message.notification!.title}: ${message.notification!.body}',
        // //         ),
        // //         backgroundColor: const Color(0xFF845EC2),
        // //         behavior: SnackBarBehavior.floating,
        // //         action: SnackBarAction(
        // //           label: 'Open',
        // //           textColor: Colors.white,
        // //           onPressed: () {
        // //             // Navigate to chat
        // //             final conversationId = message.data['conversationId'];
        // //             if (conversationId != null) {
        // //               Navigator.of(context).pushNamed(
        // //                 '/chat',
        // //                 arguments: {
        // //                   'conversationId': conversationId,
        // //                   'otherUserId': message.data['senderId'] ?? '',
        // //                   'otherUserName': message.data['senderName'] ?? '',
        // //                   'otherUserImage': '',
        // //                 },
        // //               );
        // //             }
        // //           },
        // //         ),
        // //       ),
        // //     );
        // //   }
        // });

        // Handle notification tap when app is in background
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
  
          final conversationId = message.data['conversationId'];
          if (conversationId != null && mounted) {
            Navigator.of(context).pushNamed(
              '/chat',
              arguments: {
                'conversationId': conversationId,
                'otherUserId': message.data['senderId'] ?? '',
                'otherUserName': message.data['senderName'] ?? '',
                'otherUserImage': '',
              },
            );
          }
        });

        // Check if app was opened from terminated state
        final initialMessage = await fcm.getInitialMessage();
        if (initialMessage != null) {
          print('App opened from terminated state via notification!');
          final conversationId = initialMessage.data['conversationId'];
          if (conversationId != null && mounted) {
            // Delay navigation until after build
            Future.delayed(const Duration(milliseconds: 500), () {
              if (mounted) {
                Navigator.of(context).pushNamed(
                  '/chat',
                  arguments: {
                    'conversationId': conversationId,
                    'otherUserId': initialMessage.data['senderId'] ?? '',
                    'otherUserName': initialMessage.data['senderName'] ?? '',
                    'otherUserImage': '',
                  },
                );
              }
            });
          }
        }
      } else {
   
      }
    } catch (e) {
      print('Error setting up FCM: $e');
      print('Stack trace: ${StackTrace.current}');
    }
  }

  Future<void> _loadUserData() async {
    final currentUser = FirebaseAuth.instance.currentUser!;

    try {
      final userData = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      if (userData.exists && mounted) {
        setState(() {
          _username =
              userData.data()!['username'] ?? currentUser.displayName ?? 'User';
          _imageUrl = userData.data()!['image_url'] ?? '';
          _isLoadingUserData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _username = currentUser.displayName ?? 'User';
          _imageUrl = '';
          _isLoadingUserData = false;
        });
      }
    }
  }

  Future<void> _searchUsers(String query) async {
    if (query.isEmpty) {
      setState(() {
        _isSearching = false;
        _searchResults = [];
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    final currentUserId = FirebaseAuth.instance.currentUser!.uid;

    try {
      final querySnapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: query)
          .where('username', isLessThanOrEqualTo: '$query\uf8ff')
          .get();

      final results =
          querySnapshot.docs.where((doc) => doc.id != currentUserId).toList();

      setState(() {
        _searchResults = results;
      });
    } catch (e) {
      print('Error searching users: $e');
      setState(() {
        _searchResults = [];
      });
    }
  }

  Future<void> _startConversation(
      String otherUserId, String otherUsername, String otherUserImage) async {
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;

    try {
      final existingConversation = await FirebaseFirestore.instance
          .collection('conversations')
          .where('participants', arrayContains: currentUserId)
          .get();

      String? conversationId;

      for (var doc in existingConversation.docs) {
        final participants = List<String>.from(doc.data()['participants']);
        if (participants.contains(otherUserId)) {
          conversationId = doc.id;
          break;
        }
      }

      if (conversationId == null) {
        final now = Timestamp.now();

        final newConversation =
            await FirebaseFirestore.instance.collection('conversations').add({
          'participants': [currentUserId, otherUserId],
          'participantDetails': {
            currentUserId: {
              'username': _username,
              'image_url': _imageUrl,
            },
            otherUserId: {
              'username': otherUsername,
              'image_url': otherUserImage,
            },
          },
          'lastMessage': '',
          'lastMessageTime': now,
          'createdAt': now,
        });
        conversationId = newConversation.id;
      }

      setState(() {
        _searchController.clear();
        _searchQuery = '';
        _isSearching = false;
        _searchResults = [];
      });

      if (mounted) {
        Navigator.of(context).pushNamed(
          '/chat',
          arguments: {
            'conversationId': conversationId,
            'otherUserId': otherUserId,
            'otherUserName': otherUsername,
            'otherUserImage': otherUserImage,
          },
        );
      }
    } catch (e) {
      print('Error starting conversation: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error starting conversation: ${e.toString()}'),
            backgroundColor: Colors.red.shade400,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser!;
    final currentUserId = currentUser.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Column(
          children: [
            // Header with gradient background
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    const Color(0xFF845EC2),
                    const Color(0xFF9D7FD1),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF845EC2).withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        // User avatar
                        _isLoadingUserData
                            ? Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.3),
                                  shape: BoxShape.circle,
                                ),
                                child: const Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.15),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: CircleAvatar(
                                  radius: 26,
                                  backgroundColor: Colors.white,
                                  backgroundImage: _imageUrl.isNotEmpty
                                      ? NetworkImage(_imageUrl)
                                      : null,
                                  child: _imageUrl.isEmpty
                                      ? Text(
                                          _username.isNotEmpty
                                              ? _username[0].toUpperCase()
                                              : 'U',
                                          style: const TextStyle(
                                            color: Color(0xFF845EC2),
                                            fontSize: 24,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        )
                                      : null,
                                ),
                              ),
                        const SizedBox(width: 16),
                        // Greeting text
                        Expanded(
                          child: _isLoadingUserData
                              ? Container(
                                  height: 20,
                                  width: 120,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.3),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                )
                              : Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Welcome back',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.white70,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _username,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                        ),
                        // Menu button
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.menu_rounded,
                              size: 28,
                              color: Colors.white,
                            ),
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => const ProfileScreen(),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    // Search Bar
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value.trim();
                          });
                          _searchUsers(_searchQuery);
                        },
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.black87,
                          fontWeight: FontWeight.w500,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search for users...',
                          hintStyle: TextStyle(
                            color: Colors.grey.shade400,
                            fontSize: 16,
                            fontWeight: FontWeight.w400,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: Colors.grey.shade500,
                            size: 24,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: Icon(
                                    Icons.clear_rounded,
                                    color: Colors.grey.shade500,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _searchQuery = '';
                                      _isSearching = false;
                                      _searchResults = [];
                                    });
                                  },
                                )
                              : null,
                          filled: false,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Content Area
            Expanded(
              child: _isSearching
                  ? _buildSearchResults()
                  : _buildConversationsList(currentUserId),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchResults() {
    if (_searchResults.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off_rounded,
              size: 64,
              color: Colors.grey.shade300,
            ),
            const SizedBox(height: 16),
            Text(
              'No users found',
              style: TextStyle(
                fontSize: 18,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Try a different search term',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade400,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _searchResults.length,
      separatorBuilder: (context, index) => const SizedBox(height: 4),
      itemBuilder: (ctx, index) {
        final userDoc = _searchResults[index];
        final userData = userDoc.data() as Map<String, dynamic>;
        final username = userData['username'] ?? 'Unknown';
        final imageUrl = userData['image_url'] ?? '';
        final userId = userDoc.id;

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 12,
            ),
            leading: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF845EC2).withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: CircleAvatar(
                radius: 28,
                backgroundColor: const Color(0xFF845EC2),
                backgroundImage:
                    imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
                child: imageUrl.isEmpty
                    ? Text(
                        username[0].toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
            ),
            title: Text(
              username,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: Colors.black87,
                letterSpacing: 0.2,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Tap to start conversation',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            trailing: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF845EC2).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: Color(0xFF845EC2),
                size: 20,
              ),
            ),
            onTap: () => _startConversation(userId, username, imageUrl),
          ),
        );
      },
    );
  }

  Widget _buildConversationsList(String currentUserId) {
    return StreamBuilder(
      stream: FirebaseFirestore.instance
          .collection('conversations')
          .where('participants', arrayContains: currentUserId)
          .snapshots(),
      builder: (ctx, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(
              color: Color(0xFF845EC2),
              strokeWidth: 3,
            ),
          );
        }

        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 80,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 20),
                const Text(
                  'No conversations yet',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Search for users to start chatting',
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }

        final conversations = snapshot.data!.docs;

        final sortedConversations = conversations.toList()
          ..sort((a, b) {
            final aData = a.data();
            final bData = b.data();

            final aTime = aData['lastMessageTime'] as Timestamp? ??
                aData['createdAt'] as Timestamp?;
            final bTime = bData['lastMessageTime'] as Timestamp? ??
                bData['createdAt'] as Timestamp?;

            if (aTime == null && bTime == null) return 0;
            if (aTime == null) return 1;
            if (bTime == null) return -1;

            return bTime.compareTo(aTime);
          });

        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          itemCount: sortedConversations.length,
          separatorBuilder: (context, index) => const SizedBox(height: 4),
          itemBuilder: (ctx, index) {
            final conversationDoc = sortedConversations[index];
            final conversation = conversationDoc.data();
            final conversationId = conversationDoc.id;

            final participants =
                List<String>.from(conversation['participants']);
            final otherUserId =
                participants.firstWhere((id) => id != currentUserId);

            final participantDetails =
                conversation['participantDetails'] as Map<String, dynamic>;
            final otherUserDetails = participantDetails[otherUserId];
            final otherUserName = otherUserDetails['username'] ?? 'Unknown';
            final otherUserImage = otherUserDetails['image_url'] ?? '';

            final lastMessage = conversation['lastMessage'] ?? '';
            final timestamp = conversation['lastMessageTime'] as Timestamp?;

            return ConversationTile(
              name: otherUserName,
              lastMessage: lastMessage,
              imageUrl: otherUserImage,
              timestamp: timestamp,
              conversationId: conversationId,
              currentUserId: currentUserId,
            );
          },
        );
      },
    );
  }
}