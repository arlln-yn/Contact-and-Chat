const functions = require("firebase-functions");
const admin = require("./admin"); // import directly, no recursion

const checkUsername = functions.https.onRequest(async (req, res) => {
  res.set("Access-Control-Allow-Origin", "*");
  res.set("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.set("Access-Control-Allow-Headers", "Content-Type");

  if (req.method === "OPTIONS") {
    res.status(204).send("");
    return;
  }

  if (req.method !== "POST") {
    res.status(405).json({ error: "Method Not Allowed" });
    return;
  }

  const username = req.body.username;

  if (!username || typeof username !== "string") {
    res.status(400).json({ error: "Valid username is required" });
    return;
  }

  const trimmedUsername = username.trim().toLowerCase();

  if (trimmedUsername.length < 4) {
    res.status(400).json({ error: "Username must be at least 4 characters" });
    return;
  }

  try {
    const snapshot = await admin
      .firestore()
      .collection("users")
      .where("username", "==", trimmedUsername)
      .limit(1)
      .get();

    res.json({ available: snapshot.empty, username: trimmedUsername });
  } catch (error) {
    console.error("Error checking username:", error);
    res.status(500).json({ error: "Unable to check username availability" });
  }
});

module.exports = { checkUsername };
