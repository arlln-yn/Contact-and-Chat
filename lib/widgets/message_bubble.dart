import 'package:flutter/material.dart';

// A MessageBubble for showing a single chat message on the ChatScreen.
class MessageBubble extends StatelessWidget {
  // Create a message bubble which is meant to be the first in the sequence.
  const MessageBubble.first({
    super.key,
    required this.userImage,
    required this.username,
    required this.message,
    required this.isMe,
  }) : isFirstInSequence = true;

  // Create a message bubble that continues the sequence.
  const MessageBubble.next({
    super.key,
    required this.message,
    required this.isMe,
  })  : isFirstInSequence = false,
        userImage = null,
        username = null;

  final bool isFirstInSequence;
  final String? userImage;
  final String? username;
  final String message;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: isMe ? 60 : 8,
        right: isMe ? 8 : 60,
        top: isFirstInSequence ? 16 : 2,
        bottom: 2,
      ),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // Avatar on the left for other users
          if (!isMe && isFirstInSequence && userImage != null)
            Padding(
              padding: const EdgeInsets.only(right: 10, bottom: 4),
              child: CircleAvatar(
                backgroundImage: NetworkImage(userImage!),
                backgroundColor: const Color(0xFF845EC2).withOpacity(0.3),
                radius: 20,
              ),
            )
          else if (!isMe)
            const SizedBox(width: 50),

          // Message content
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                // Username for first message
                if (isFirstInSequence && username != null)
                  Padding(
                    padding: EdgeInsets.only(
                      left: isMe ? 0 : 12,
                      right: isMe ? 12 : 0,
                      bottom: 4,
                    ),
                    child: Text(
                      username!,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isMe
                            ? const Color(0xFF845EC2)
                            : Colors.grey[700],
                      ),
                    ),
                  ),

                // Message bubble
                Container(
                  decoration: BoxDecoration(
                    gradient: isMe
                        ? const LinearGradient(
                            colors: [
                              Color(0xFF845EC2),
                              Color(0xFF9D76C1),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    color: isMe ? null : Color(0xFF4B4453),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(20),
                      topRight: const Radius.circular(20),
                      bottomLeft: Radius.circular(isMe ? 20 : 4),
                      bottomRight: Radius.circular(isMe ? 4 : 20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: isMe
                            ? const Color(0xFF845EC2).withOpacity(0.3)
                            : Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  child: Text(
                    message,
                    style: TextStyle(
                      height: 1.4,
                      fontSize: 15,
                      color: Colors.white,
                    ),
                    softWrap: true,
                  ),
                ),
              ],
            ),
          ),

          // Avatar on the right for current user
          if (isMe && isFirstInSequence && userImage != null)
            Padding(
              padding: const EdgeInsets.only(left: 10, bottom: 4),
              child: CircleAvatar(
                backgroundImage: NetworkImage(userImage!),
                backgroundColor: const Color(0xFF845EC2).withOpacity(0.3),
                radius: 20,
              ),
            )
          else if (isMe)
            const SizedBox(width: 50),
        ],
      ),
    );
  }
}