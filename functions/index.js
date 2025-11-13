const admin = require("./admin");
const { checkUsername } = require("./checkUsername");
const functionsV2 = require("firebase-functions/v2");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { logger } = require("firebase-functions/v2");

exports.checkUsername = checkUsername;

// Send notification when a new message is created in a conversation
exports.sendMessageNotification = onDocumentCreated(
  "conversations/{conversationId}/messages/{messageId}",
  async (event) => {
    try {
      const messageData = event.data.data();
      const conversationId = event.params.conversationId;
      
      logger.info("New message created", {
        conversationId,
        messageData,
      });

      // Get conversation details
      const conversationDoc = await admin
        .firestore()
        .collection("conversations")
        .doc(conversationId)
        .get();

      if (!conversationDoc.exists) {
        logger.error("Conversation not found", { conversationId });
        return;
      }

      const conversationData = conversationDoc.data();
      const participants = conversationData.participants || [];
      const senderId = messageData.userId;

      // Get the recipient (the other participant)
      const recipientId = participants.find((id) => id !== senderId);

      if (!recipientId) {
        logger.error("Recipient not found");
        return;
      }

      // Get recipient's FCM tokens
      const recipientDoc = await admin
        .firestore()
        .collection("users")
        .doc(recipientId)
        .get();

      if (!recipientDoc.exists) {
        logger.error("Recipient user not found", { recipientId });
        return;
      }

      const recipientData = recipientDoc.data();
      const fcmTokens = recipientData.fcmTokens || [];

      if (fcmTokens.length === 0) {
        logger.info("Recipient has no FCM tokens");
        return;
      }

      // Prepare notification payload
      const senderName = messageData.username || "Someone";
      const messageText = messageData.text || "New message";
      
      // Truncate message if too long
      const truncatedMessage = messageText.length > 100 
        ? messageText.substring(0, 100) + "..." 
        : messageText;

      const payload = {
        notification: {
          title: senderName,
          body: truncatedMessage,
        },
        data: {
          click_action: "FLUTTER_NOTIFICATION_CLICK",
          conversationId: conversationId,
          senderId: senderId,
          senderName: senderName,
          type: "chat_message",
        },
        android: {
          priority: "high",
          notification: {
            channelId: "chat_messages",
            sound: "default",
            priority: "high",
          },
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
              badge: 1,
            },
          },
        },
      };

      // Send to all recipient's devices
      const promises = fcmTokens.map(async (token) => {
        try {
          const response = await admin.messaging().send({
            ...payload,
            token: token,
          });
          logger.info("Notification sent successfully", {
            tokenPreview: token.substring(0, 20) + "...",
            response,
          });
          return { success: true, token };
        } catch (error) {
          logger.error("Error sending to token", {
            tokenPreview: token.substring(0, 20) + "...",
            error: error.message,
          });

          // Remove invalid tokens
          if (
            error.code === "messaging/invalid-registration-token" ||
            error.code === "messaging/registration-token-not-registered"
          ) {
            await admin
              .firestore()
              .collection("users")
              .doc(recipientId)
              .update({
                fcmTokens: admin.firestore.FieldValue.arrayRemove(token),
              });
            logger.info("Removed invalid token");
          }
          return { success: false, token, error };
        }
      });

      const results = await Promise.all(promises);
      const successCount = results.filter((r) => r.success).length;
      
      logger.info("Notification sending completed", {
        total: fcmTokens.length,
        successful: successCount,
        failed: fcmTokens.length - successCount,
      });
    } catch (error) {
      logger.error("Error in notification function", { 
        error: error.message,
        stack: error.stack 
      });
    }
  }
);