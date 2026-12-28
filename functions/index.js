const { onRequest } = require("firebase-functions/v2/https");
const admin = require("firebase-admin");
const crypto = require("crypto");

admin.initializeApp();

const db = admin.database();

function send(res, status, body) {
  res.status(status).json(body);
}

function cleanCode(value) {
  return String(value || "").trim().toUpperCase().replace(/[^A-Z0-9]/g, "");
}

function safeText(value, maxLength) {
  return typeof value === "string" ? value.trim().slice(0, maxLength) : "";
}

function validPostId(value) {
  return typeof value === "string" &&
    /^[A-Za-z0-9_-]{1,128}$/.test(value);
}

function safeList(value, maxItems = 20) {
  if (!Array.isArray(value)) return [];
  return value
    .map(item => safeText(String(item), 40))
    .filter(Boolean)
    .slice(0, maxItems);
}

function safeAvatar(value) {
  if (typeof value !== "string") return null;
  try {
    const url = new URL(value);
    return url.protocol === "https:" ? url.toString() : null;
  } catch (_) {
    return null;
  }
}


async function optionalAuthenticatedUid(req) {
  const header = req.headers.authorization || "";
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) return null;

  try {
    const decoded = await admin.auth().verifyIdToken(match[1]);
    return decoded.uid;
  } catch (_) {
    throw echoError(401, "Authentication could not be verified.");
  }
}

function privateProfilePreview(uid, profile) {
  return {
    userId: uid,
    displayName: safeText(profile.displayName || profile.name, 80) || "DUDIVO User",
    avatarUrl: safeAvatar(profile.avatarUrl),
    privatePreview: true
  };
}

function privateProfileDetails(uid, profile) {
  return {
    userId: uid,
    displayName: safeText(profile.displayName || profile.name, 80) || "DUDIVO User",
    username: safeText(profile.username, 30),
    bio: safeText(profile.bio, 500),
    avatarUrl: safeAvatar(profile.avatarUrl),
    age: Number.isInteger(Number(profile.age)) ? Number(profile.age) : null,
    gender: safeText(profile.gender, 40),
    location: safeText(profile.location, 120),
    languages: safeList(profile.languages),
    interests: safeList(profile.interests),
    createdAt: Number(profile.createdAt) || null,
    privatePreview: false
  };
}

async function canViewPrivateProfile(ownerId, viewerId) {
  if (!viewerId) return false;
  if (ownerId === viewerId) return true;

  const pairSnapshot = await db
    .ref(`echo_pairs/${echoPairKey(ownerId, viewerId)}`)
    .get();

  const pair = pairSnapshot.val() || {};
  const accepted =
    pair.status === "accepted" &&
    (
      (pair.senderId === ownerId && pair.receiverId === viewerId) ||
      (pair.senderId === viewerId && pair.receiverId === ownerId)
    );

  if (!accepted) return false;

  try {
    await assertEchoNotBlocked(ownerId, viewerId);
    return true;
  } catch (_) {
    return false;
  }
}

async function getProfileForViewer(uid, viewerId) {
  if (viewerId && uid !== viewerId) {
    await assertEchoNotBlocked(uid, viewerId);
  }

  const [userSnapshot, privacySnapshot] = await Promise.all([
    db.ref(`users/${uid}`).get(),
    db.ref(`profile_privacy/${uid}/discoverable`).get()
  ]);

  if (!userSnapshot.exists()) {
    throw echoError(404, "Profile unavailable.");
  }

  const profile = userSnapshot.val() || {};
  const discoverable = privacySnapshot.val() === true;

  if (discoverable) {
    const publicSnapshot = await db.ref(`public_profiles/${uid}`).get();
    const publicProfile = publicSnapshot.val();

    if (publicProfile) {
      // Never return stored public-profile records without applying
      // the approved public field allowlist.
      return {
        userId: uid,
        profileCode: safeText(publicProfile.profileCode, 30),
        displayName:
          safeText(publicProfile.displayName, 80) || "DUDIVO User",
        username: safeText(publicProfile.username, 30),
        bio: safeText(publicProfile.bio, 500),
        avatarUrl: safeAvatar(publicProfile.avatarUrl),
        languages: safeList(publicProfile.languages),
        interests: safeList(publicProfile.interests),
        createdAt: Number(publicProfile.createdAt) || Date.now(),
        updatedAt: Number(publicProfile.updatedAt) || null
      };
    }

    // Rebuild only from the approved public allowlist.
    return {
      userId: uid,
      profileCode: safeText(profile.profileCode, 30),
      displayName: safeText(profile.displayName || profile.name, 80) || "DUDIVO User",
      username: safeText(profile.username, 30),
      bio: safeText(profile.bio, 500),
      avatarUrl: safeAvatar(profile.avatarUrl),
      languages: safeList(profile.languages),
      interests: safeList(profile.interests),
      createdAt: Number(profile.createdAt) || Date.now()
    };
  }

  if (await canViewPrivateProfile(uid, viewerId)) {
    return privateProfileDetails(uid, profile);
  }

  return privateProfilePreview(uid, profile);
}

async function authenticatedUid(req) {
  const header = req.headers.authorization || "";
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) {
    const error = new Error("Authentication required.");
    error.status = 401;
    throw error;
  }
  try {
    const decoded = await admin.auth().verifyIdToken(match[1]);
    return decoded.uid;
  } catch (_) {
    throw echoError(401, "Authentication could not be verified.");
  }
}

async function reserveCode(path, requestedCode, ownerId) {
  const requested = cleanCode(requestedCode);
  const candidates = [];

  if (requested.length >= 6 && requested.length <= 20) {
    candidates.push(requested);
  }

  for (let i = 0; i < 12; i++) {
    candidates.push(crypto.randomBytes(5).toString("hex").toUpperCase());
  }

  for (const candidate of candidates) {
    const result = await db.ref(`${path}/${candidate}`).transaction(current => {
      if (current === null || current === ownerId) return ownerId;
      return;
    });

    if (result.committed) return candidate;
  }

  throw new Error("Could not reserve a unique share code. Please try again.");
}

async function publishProfile(uid) {
  const snapshot = await db.ref(`users/${uid}`).get();
  if (!snapshot.exists()) throw new Error("Profile not found.");

  const profile = snapshot.val() || {};
  const privacySnapshot = await db
    .ref(`profile_privacy/${uid}/discoverable`)
    .get();

  // Missing privacy state is private by default.
  const discoverable = privacySnapshot.val() === true;
  const code = await reserveCode("profile_codes", profile.profileCode, uid);

  await db.ref(`users/${uid}/profileCode`).set(code);

  // Keep the code mapping for private profiles so existing links can
  // resolve to a minimal private preview instead of exposing profile data.
  await db.ref(`profile_codes/${code}`).set(uid);

  if (!discoverable) {
    await db.ref(`public_profiles/${uid}`).remove();
    return { profileCode: code, discoverable: false };
  }

  const publicProfile = {
    userId: uid,
    profileCode: code,
    displayName: safeText(profile.displayName || profile.name, 80) || "DUDIVO User",
    username: safeText(profile.username, 30),
    bio: safeText(profile.bio, 500),
    avatarUrl: safeAvatar(profile.avatarUrl),
    languages: safeList(profile.languages),
    interests: safeList(profile.interests),
    createdAt: Number(profile.createdAt) || Date.now(),
    updatedAt: Date.now()
  };

  await db.ref(`public_profiles/${uid}`).set(publicProfile);
  return { profileCode: code, discoverable: true };
}

async function publishPost(uid, body) {
  const postId = safeText(body.postId, 128);
  const title = safeText(body.title, 120);
  const content = safeText(body.content, 5000);

  if (!validPostId(postId) || !content) {
    const error = new Error("A valid post ID and post text are required.");
    error.status = 400;
    throw error;
  }

  const postRef = db.ref(`public_posts/${postId}`);
  const existing = await postRef.get();

  if (existing.exists() && existing.child("creatorId").val() !== uid) {
    const error = new Error("You cannot publish this post.");
    error.status = 403;
    throw error;
  }

  const code = await reserveCode(
    "post_codes",
    existing.child("shareCode").val(),
    postId
  );

  const createdAt = Number(body.createdAt) || Date.now();

  await postRef.set({
    id: postId,
    creatorId: uid,
    title: title || "Conversation",
    content,
    createdAt,
    shareCode: code
  });

  return { shareCode: code };
}


function echoError(status, message) {
  const error = new Error(message);
  error.status = status;
  return error;
}

function echoPairKey(firstId, secondId) {
  return crypto
    .createHash("sha256")
    .update([firstId, secondId].sort().join("\0"))
    .digest("hex");
}

function validEchoUserId(value) {
  const id = safeText(value, 128);
  if (
    !id ||
    id.includes("/") ||
    id.includes(".") ||
    id.includes("#") ||
    id.includes("$") ||
    id.includes("[") ||
    id.includes("]")
  ) {
    return "";
  }
  return id;
}

function validEchoRequestId(value) {
  const id = safeText(value, 128);
  return /^[A-Za-z0-9_-]+$/.test(id) ? id : "";
}

async function assertEchoNotBlocked(firstId, secondId) {
  const [firstBlock, secondBlock] = await Promise.all([
    db.ref(`blocks/${firstId}/${secondId}`).get(),
    db.ref(`blocks/${secondId}/${firstId}`).get()
  ]);

  const blocked = [firstBlock, secondBlock].some(snapshot => {
    return snapshot.exists() && snapshot.val() !== false;
  });

  if (blocked) {
    throw echoError(403, "This connection is unavailable.");
  }
}

async function assertAccountNotRestricted(uid) {
  const [permanentSnapshot, temporarySnapshot] = await Promise.all([
    db.ref("permanent_bans")
      .orderByChild("userId")
      .equalTo(uid)
      .get(),
    db.ref("temporary_bans")
      .orderByChild("userId")
      .equalTo(uid)
      .get()
  ]);

  const permanentBans = permanentSnapshot.val() || {};
  const temporaryBans = temporarySnapshot.val() || {};
  const now = Date.now();

  const hasActivePermanentBan = Object.values(permanentBans).some(ban => {
    return ban &&
      ban.active === true &&
      !ban.revokedAt;
  });

  const hasActiveTemporaryBan = Object.values(temporaryBans).some(ban => {
    if (
      !ban ||
      ban.active !== true ||
      ban.liftedAt ||
      ban.revokedAt
    ) {
      return false;
    }

    const expiresAt = Date.parse(String(ban.expiresAt || ""));
    return Number.isFinite(expiresAt) && expiresAt > now;
  });

  if (hasActivePermanentBan || hasActiveTemporaryBan) {
    throw echoError(403, "This account is currently restricted.");
  }
}

async function getEchoState(uid) {
  const [requestsSnapshot, echoesSnapshot] = await Promise.all([
    db.ref(`echo_requests/${uid}`).get(),
    db.ref(`echoes/${uid}`).get()
  ]);

  return {
    requests: requestsSnapshot.val() || {},
    echoes: echoesSnapshot.val() || {}
  };
}

async function createEchoRequest(senderId, receiverId) {
  if (!receiverId || senderId === receiverId) {
    throw echoError(400, "A valid recipient is required.");
  }

  await assertAccountNotRestricted(senderId);

  const receiverSnapshot = await db.ref(`users/${receiverId}`).get();

  if (!receiverSnapshot.exists()) {
    throw echoError(404, "This user is unavailable.");
  }

  await assertEchoNotBlocked(senderId, receiverId);

  const pairKey = echoPairKey(senderId, receiverId);
  const pairRef = db.ref(`echo_pairs/${pairKey}`);
  const requestId =
    "echo-request-" + crypto.randomBytes(16).toString("hex");
  const now = Date.now();

  const request = {
    id: requestId,
    senderId,
    receiverId,
    status: "pending",
    createdAt: now,
    updatedAt: null
  };

  const pairRecord = {
    requestId,
    senderId,
    receiverId,
    status: "pending",
    createdAt: now,
    updatedAt: now
  };

  const transaction = await pairRef.transaction(current => {
    if (
      current &&
      (current.status === "pending" || current.status === "accepted")
    ) {
      return;
    }
    return pairRecord;
  });

  if (!transaction.committed) {
    const current = transaction.snapshot.val() || {};

    if (current.status === "accepted") {
      return {
        created: false,
        connected: true
      };
    }

    if (current.status === "pending") {
      return {
        created: false,
        alreadyPending: true,
        requestId: current.requestId || null
      };
    }

    throw echoError(409, "The request could not be created. Try again.");
  }

  const updates = {};
  updates[`echo_requests/${senderId}/${requestId}`] = request;
  updates[`echo_requests/${receiverId}/${requestId}`] = request;

  try {
    await db.ref().update(updates);
  } catch (error) {
    // Do not leave a pair lock permanently pending if the mirrored
    // request records could not be written.
    await pairRef.transaction(current => {
      if (
        current &&
        current.requestId === requestId &&
        current.status === "pending"
      ) {
        return {
          ...current,
          status: "cancelled",
          updatedAt: Date.now()
        };
      }
      return;
    });
    throw error;
  }

  return {
    created: true,
    request
  };
}

async function transitionEchoRequest(uid, requestId, action) {
  const requestSnapshot = await db
    .ref(`echo_requests/${uid}/${requestId}`)
    .get();

  if (!requestSnapshot.exists()) {
    throw echoError(404, "Echo request not found.");
  }

  const request = requestSnapshot.val() || {};
  const senderId = validEchoUserId(request.senderId);
  const receiverId = validEchoUserId(request.receiverId);

  if (!senderId || !receiverId || senderId === receiverId) {
    throw echoError(400, "Invalid Echo request.");
  }

  if (
    (action === "accept" || action === "decline") &&
    uid !== receiverId
  ) {
    throw echoError(403, "Only the recipient can respond.");
  }

  if (action === "cancel" && uid !== senderId) {
    throw echoError(403, "Only the sender can cancel this request.");
  }

  if (action === "accept") {
    await assertAccountNotRestricted(uid);
    await assertEchoNotBlocked(senderId, receiverId);
  }

  const pairKey = echoPairKey(senderId, receiverId);
  const pairRef = db.ref(`echo_pairs/${pairKey}`);
  const nextStatus = {
    accept: "accepted",
    decline: "declined",
    cancel: "cancelled"
  }[action];

  const now = Date.now();

  const transaction = await pairRef.transaction(current => {
    if (
      !current ||
      current.requestId !== requestId ||
      current.senderId !== senderId ||
      current.receiverId !== receiverId ||
      current.status !== "pending"
    ) {
      return;
    }

    return {
      ...current,
      status: nextStatus,
      updatedAt: now
    };
  });

  const currentPair = transaction.snapshot.val() || {};

  // Permit a repeated identical action to repair mirrored records.
  if (
    !transaction.committed &&
    !(
      currentPair.requestId === requestId &&
      currentPair.status === nextStatus
    )
  ) {
    throw echoError(409, "This request is no longer pending.");
  }

  const updatedRequest = {
    ...request,
    status: nextStatus,
    updatedAt: currentPair.updatedAt || now
  };

  const updates = {};
  updates[`echo_requests/${senderId}/${requestId}`] = updatedRequest;
  updates[`echo_requests/${receiverId}/${requestId}`] = updatedRequest;

  if (action === "accept") {
    updates[`echoes/${senderId}/${receiverId}`] = true;
    updates[`echoes/${receiverId}/${senderId}`] = true;
  }

  await db.ref().update(updates);

  return {
    updated: true,
    request: updatedRequest,
    connected: action === "accept"
  };
}

async function removeEchoConnection(uid, targetId) {
  if (!targetId || uid === targetId) {
    throw echoError(400, "A valid user is required.");
  }

  const pairKey = echoPairKey(uid, targetId);
  const pairRef = db.ref(`echo_pairs/${pairKey}`);
  const now = Date.now();

  const transaction = await pairRef.transaction(current => {
    if (
      !current ||
      current.status !== "accepted" ||
      !(
        (current.senderId === uid && current.receiverId === targetId) ||
        (current.senderId === targetId && current.receiverId === uid)
      )
    ) {
      return;
    }

    return {
      ...current,
      status: "removed",
      removedBy: uid,
      updatedAt: now
    };
  });

  const current = transaction.snapshot.val() || {};

  if (
    !transaction.committed &&
    !(
      current.status === "removed" &&
      current.removedBy === uid
    )
  ) {
    throw echoError(404, "Echo connection not found.");
  }

  const updates = {};
  updates[`echoes/${uid}/${targetId}`] = null;
  updates[`echoes/${targetId}/${uid}`] = null;

  await db.ref().update(updates);

  return { removed: true };
}

exports.publicLinks = onRequest(
  { region: "us-central1", cors: true, maxInstances: 10 },
  async (req, res) => {
    try {
      const parts = String(req.path || "/")
        .split("/")
        .filter(Boolean)
        .map(decodeURIComponent);

      // Profile links return public data or a private preview.
      // An authenticated owner or accepted Echo connection may see
      // the approved private-profile fields.
      if (req.method === "GET" && parts[0] === "profile" && parts[1]) {
        const code = cleanCode(parts[1]);
        const uid = (await db.ref(`profile_codes/${code}`).get()).val();
        if (!uid) return send(res, 404, { error: "Profile unavailable." });

        const viewerId = await optionalAuthenticatedUid(req);
        const profile = await getProfileForViewer(uid, viewerId);
        return send(res, 200, profile);
      }

      // Resolve a user ID through the same privacy checks.
      if (
        req.method === "GET" &&
        ["profile-user", "profile-by-user"].includes(parts[0]) &&
        parts[1]
      ) {
        const targetId = validEchoUserId(parts[1]);
        if (!targetId) return send(res, 400, { error: "Invalid user ID." });

        const viewerId = await optionalAuthenticatedUid(req);
        const profile = await getProfileForViewer(targetId, viewerId);

        if (parts[0] === "profile-by-user") {
          return send(res, 200, {
            ...(profile.privatePreview === true
              ? { privatePreview: true }
              : {}),
            ...(profile.profileCode
              ? { profileCode: profile.profileCode }
              : {})
          });
        }

        return send(res, 200, profile);
      }

      // Public post lookup by share code.
      if (req.method === "GET" && parts[0] === "post" && parts[1]) {
        const code = cleanCode(parts[1]);
        const postId = (await db.ref(`post_codes/${code}`).get()).val();
        if (!postId) return send(res, 404, { error: "Post unavailable." });

        const post = (await db.ref(`public_posts/${postId}`).get()).val();
        if (!post || typeof post !== "object") {
          return send(res, 404, { error: "Post unavailable." });
        }

        const storedCode = cleanCode(post.shareCode);
        if (
          storedCode !== code ||
          !validPostId(postId) ||
          safeText(post.creatorId, 128) === "" ||
          safeText(post.content, 5000) === ""
        ) {
          return send(res, 404, { error: "Post unavailable." });
        }

        const publicPost = {
          id: postId,
          creatorId: safeText(post.creatorId, 128),
          title: safeText(post.title, 120) || "Conversation",
          content: safeText(post.content, 5000),
          createdAt: Number.isFinite(Number(post.createdAt))
            ? Number(post.createdAt)
            : 0,
          shareCode: storedCode
        };

        return send(res, 200, publicPost);
      }

      const uid = await authenticatedUid(req);

      if (req.method === "GET" && parts[0] === "echo-state") {
        const state = await getEchoState(uid);
        return send(res, 200, state);
      }

      if (req.method === "POST" && parts[0] === "echo-send") {
        const receiverId = validEchoUserId(req.body?.receiverId);
        const result = await createEchoRequest(uid, receiverId);
        return send(res, 200, result);
      }

      if (
        req.method === "POST" &&
        ["echo-accept", "echo-decline", "echo-cancel"].includes(parts[0])
      ) {
        const requestId = validEchoRequestId(req.body?.requestId);

        if (!requestId) {
          return send(res, 400, { error: "A valid request ID is required." });
        }

        const action = parts[0].replace("echo-", "");
        const result = await transitionEchoRequest(uid, requestId, action);
        return send(res, 200, result);
      }

      if (req.method === "POST" && parts[0] === "echo-remove") {
        const targetId = validEchoUserId(req.body?.targetId);
        const result = await removeEchoConnection(uid, targetId);
        return send(res, 200, result);
      }



      if (req.method === "GET" && parts[0] === "profile-privacy") {
        const snapshot = await db
          .ref(`profile_privacy/${uid}/discoverable`)
          .get();

        return send(res, 200, {
          discoverable: snapshot.val() === true
        });
      }

      if (req.method === "POST" && parts[0] === "profile-privacy") {
        if (typeof req.body?.discoverable !== "boolean") {
          return send(res, 400, {
            error: "A valid discoverability setting is required."
          });
        }

        await db.ref(`profile_privacy/${uid}/discoverable`).set(
          req.body.discoverable
        );

        const result = await publishProfile(uid);
        return send(res, 200, result);
      }

      // Compatibility endpoint: never trust a client-supplied privacy value.
      if (req.method === "POST" && parts[0] === "profile-publish") {
        const result = await publishProfile(uid);
        return send(res, 200, result);
      }

      if (req.method === "POST" && parts[0] === "post-publish") {
        const result = await publishPost(uid, req.body || {});
        return send(res, 200, result);
      }

      if (req.method === "POST" && parts[0] === "post-update") {
        const body = req.body || {};
        const postId = safeText(body.postId, 128);
        if (!validPostId(postId)) {
          return send(res, 400, { error: "A valid post ID is required." });
        }

        const ref = db.ref(`public_posts/${postId}`);
        const snapshot = await ref.get();
        if (!snapshot.exists()) {
          return send(res, 200, { updated: false, notPublished: true });
        }
        if (snapshot.child("creatorId").val() !== uid) {
          return send(res, 403, { error: "Not allowed." });
        }

        const content = safeText(body.content, 5000);
        if (!content) {
          return send(res, 400, { error: "Post text cannot be empty." });
        }

        await ref.update({
          title: safeText(body.title, 120) || "Conversation",
          content
        });
        return send(res, 200, { updated: true });
      }

      if (req.method === "POST" && parts[0] === "post-delete") {
        const postId = safeText(req.body?.postId, 128);
        if (!validPostId(postId)) {
          return send(res, 400, { error: "A valid post ID is required." });
        }

        const ref = db.ref(`public_posts/${postId}`);
        const snapshot = await ref.get();
        if (!snapshot.exists()) return send(res, 200, { deleted: true });
        if (snapshot.child("creatorId").val() !== uid) {
          return send(res, 403, { error: "Not allowed." });
        }

        const code = snapshot.child("shareCode").val();
        await ref.remove();
        if (code) await db.ref(`post_codes/${cleanCode(code)}`).remove();
        return send(res, 200, { deleted: true });
      }

      return send(res, 404, { error: "Endpoint not found." });
    } catch (error) {
      const status = Number(error.status) || 500;
      if (status >= 500) console.error("publicLinks error:", error);
      return send(res, status, {
        error: status === 500 ? "The link service is temporarily unavailable." : error.message
      });
    }
  }
);
