/** Validates Firebase Storage download URLs; resolves gs:// to https for seed scripts. */
const { SAINT_MEDIA_BUCKET } = require("../saint_media_bucket");

const FIREBASE_STORAGE_PREFIX = "https://firebasestorage.googleapis.com/";
const DEFAULT_BUCKET = SAINT_MEDIA_BUCKET;

const PLACEHOLDER_MARKERS = ["PASTE_", "TODO", "YOUR_TOKEN"];

function isValidFirestoreMediaUrl(raw, envName) {
  if (typeof raw !== "string") {
    return { ok: false, error: `${envName} is not set` };
  }
  const url = raw.trim();
  if (url.length === 0) {
    return { ok: false, error: `${envName} is empty` };
  }
  if (url.startsWith("gs://") || (url.startsWith("/") && !url.startsWith("http"))) {
    return {
      ok: false,
      error: `${envName} must be resolved to https (use gs:// with seed_holy_archangels.js)`,
    };
  }
  if (!url.startsWith(FIREBASE_STORAGE_PREFIX)) {
    return {
      ok: false,
      error: `${envName} must start with ${FIREBASE_STORAGE_PREFIX}`,
    };
  }
  if (!url.includes("alt=media")) {
    return {
      ok: false,
      error: `${envName} must be a Firebase download URL (include alt=media)`,
    };
  }
  const upper = url.toUpperCase();
  for (const marker of PLACEHOLDER_MARKERS) {
    if (upper.includes(marker.toUpperCase())) {
      return { ok: false, error: `${envName} looks like a placeholder` };
    }
  }
  return { ok: true, value: url };
}

function parseStorageReference(raw) {
  const trimmed = raw.trim();
  if (trimmed.startsWith("gs://")) {
    const without = trimmed.slice("gs://".length);
    const slash = without.indexOf("/");
    if (slash <= 0) return null;
    return {
      bucket: without.slice(0, slash),
      objectPath: without.slice(slash + 1),
    };
  }
  if (
    trimmed.startsWith("Saints/") ||
    trimmed.startsWith("saints/")
  ) {
    return { bucket: DEFAULT_BUCKET, objectPath: trimmed };
  }
  return null;
}

function buildDownloadUrl(bucketName, objectPath, token) {
  const encoded = encodeURIComponent(objectPath);
  return `https://firebasestorage.googleapis.com/v0/b/${bucketName}/o/${encoded}?alt=media&token=${token}`;
}

function storagePathFromDownloadUrl(url) {
  try {
    const u = new URL(url.trim());
    if (!u.hostname.includes("firebasestorage.googleapis.com")) return null;
    const m = u.pathname.match(/^\/v0\/b\/[^/]+\/o\/(.+)$/);
    if (!m) return null;
    return decodeURIComponent(m[1]);
  } catch (_) {
    return null;
  }
}

async function resolveMediaInput(raw, envName, adminStorage) {
  const trimmed = (raw || "").trim();
  if (!trimmed) {
    return { ok: false, error: `${envName} is not set` };
  }
  if (trimmed.startsWith("https://")) {
    return isValidFirestoreMediaUrl(trimmed, envName);
  }

  const ref = parseStorageReference(trimmed);
  if (!ref) {
    return isValidFirestoreMediaUrl(trimmed, envName);
  }

  const bucket = adminStorage.bucket(ref.bucket);
  const file = bucket.file(ref.objectPath);
  const [exists] = await file.exists();
  if (!exists) {
    return {
      ok: false,
      error: `${envName}: object not found gs://${ref.bucket}/${ref.objectPath}`,
    };
  }
  const [meta] = await file.getMetadata();
  let token = meta.metadata?.firebaseStorageDownloadTokens;
  if (typeof token === "string" && token.includes(",")) {
    token = token.split(",")[0].trim();
  }
  if (!token) {
    return {
      ok: false,
      error: `${envName}: no download token — use Firebase Console Copy download URL`,
    };
  }
  const url = buildDownloadUrl(ref.bucket, ref.objectPath, token);
  return isValidFirestoreMediaUrl(url, envName);
}

/** Firestore may store only https download URLs — never gs:// or PASTE placeholders. */
function finalMediaUrlOrRefuse(url, envName) {
  if (typeof url !== "string" || url.trim().length === 0) {
    return { ok: false, error: `${envName} is missing` };
  }
  const value = url.trim();
  if (value.startsWith("gs://")) {
    return { ok: false, error: `${envName} is gs://` };
  }
  if (value.toUpperCase().includes("PASTE")) {
    return { ok: false, error: `${envName} contains PASTE` };
  }
  return isValidFirestoreMediaUrl(value, envName);
}

const FAUSTINA_STORAGE = {
  landscape:
    "gs://wwjd-di-e36ce.firebasestorage.app/Saints/2026-10-05-faustina/landscape.mp4",
  portrait:
    "gs://wwjd-di-e36ce.firebasestorage.app/Saints/2026-10-05-faustina/portrait.mp4",
  poster:
    "gs://wwjd-di-e36ce.firebasestorage.app/Saints/2026-10-05-faustina/poster.png",
};

/**
 * St. Faustina. Env may be gs:// or https; the returned fields are download URLs only.
 * Missing, unresolved gs://, or PASTE refuses the seed.
 */
async function readFaustinaMediaUrls(adminStorage) {
  const specs = [
    [
      process.env.FAUSTINA_VIDEO_LANDSCAPE_URL || FAUSTINA_STORAGE.landscape,
      "FAUSTINA_VIDEO_LANDSCAPE_URL",
      "videoLandscapeUrl",
    ],
    [
      process.env.FAUSTINA_VIDEO_PORTRAIT_URL || FAUSTINA_STORAGE.portrait,
      "FAUSTINA_VIDEO_PORTRAIT_URL",
      "videoPortraitUrl",
    ],
    [
      process.env.FAUSTINA_POSTER_PORTRAIT_URL || FAUSTINA_STORAGE.poster,
      "FAUSTINA_POSTER_PORTRAIT_URL",
      "posterPortraitUrl",
    ],
  ];

  const resolved = {};
  for (const [raw, envName, field] of specs) {
    if (typeof raw !== "string" || raw.trim().length === 0) {
      return { ok: false, error: `${envName} is missing` };
    }
    if (raw.toUpperCase().includes("PASTE")) {
      return { ok: false, error: `${envName} contains PASTE` };
    }

    const media = await resolveMediaInput(raw, envName, adminStorage);
    if (!media.ok) return { ok: false, error: media.error };

    const checked = finalMediaUrlOrRefuse(media.value, envName);
    if (!checked.ok) return { ok: false, error: checked.error };
    resolved[field] = checked.value;
  }

  return { ok: true, ...resolved };
}

async function readHolyArchangelsMediaUrls(adminStorage) {
  const landscapeRaw = process.env.ARCHANGELS_VIDEO_LANDSCAPE_URL || "";
  const portraitRaw = process.env.ARCHANGELS_VIDEO_PORTRAIT_URL || "";
  const posterRaw = process.env.ARCHANGELS_POSTER_PORTRAIT_URL || "";

  const landscape = await resolveMediaInput(
    landscapeRaw,
    "ARCHANGELS_VIDEO_LANDSCAPE_URL",
    adminStorage
  );
  if (!landscape.ok) return { ok: false, error: landscape.error };

  const portraitSource =
    portraitRaw.trim().length > 0 ? portraitRaw : landscapeRaw || landscape.value;
  const portrait = await resolveMediaInput(
    portraitSource,
    portraitRaw.trim().length > 0
      ? "ARCHANGELS_VIDEO_PORTRAIT_URL"
      : "ARCHANGELS_VIDEO_PORTRAIT_URL (defaults to landscape)",
    adminStorage
  );
  if (!portrait.ok) return { ok: false, error: portrait.error };

  const poster = await resolveMediaInput(
    posterRaw,
    "ARCHANGELS_POSTER_PORTRAIT_URL",
    adminStorage
  );
  if (!poster.ok) return { ok: false, error: poster.error };

  return {
    ok: true,
    videoLandscapeUrl: landscape.value,
    videoPortraitUrl: portrait.value,
    posterPortraitUrl: poster.value,
  };
}

const ANDREW_THE_APOSTLE_ID = "andrew-the-apostle";

/** Storage object paths for saints/andrew-the-apostle (bucket: SAINT_MEDIA_BUCKET). */
const ANDREW_THE_APOSTLE_PATHS = {
  videoLandscapeUrl: "Saints/2026-11-30-andrew-the-apostle/landscape.mp4",
  videoPortraitUrl: "Saints/2026-11-30-andrew-the-apostle/portrait.mp4",
  posterPortraitUrl: "Saints/2026-11-30-andrew-the-apostle/poster.png",
};

/**
 * Download URLs for saints/andrew-the-apostle.
 * This module is the only place these URLs are written. Env may override
 * with another https download URL; gs:// and PASTE are refused.
 */
const ANDREW_THE_APOSTLE_MEDIA = {
  videoLandscapeUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-11-30-andrew-the-apostle%2Flandscape.mp4?alt=media&token=15e1af86-4d0d-4ee6-beec-d24c16b1ed87",
  videoPortraitUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-11-30-andrew-the-apostle%2Fportrait.mp4?alt=media&token=15766862-1718-44e6-8d68-f1aadcdb31b6",
  posterPortraitUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-11-30-andrew-the-apostle%2Fposter.png?alt=media&token=ca4b618e-34f7-48ef-a9f1-af0e78638a47",
};

function bucketFromDownloadUrl(url) {
  try {
    const u = new URL(url.trim());
    const m = u.pathname.match(/^\/v0\/b\/([^/]+)\/o\/.+$/);
    return m ? decodeURIComponent(m[1]) : null;
  } catch (_) {
    return null;
  }
}

/**
 * St. Andrew the Apostle (saints/andrew-the-apostle).
 * Defaults are the Console download URLs above. An env value, when set,
 * must already be https in SAINT_MEDIA_BUCKET.
 */
function readAndrewTheApostleMediaUrls() {
  const specs = [
    [
      process.env.ANDREW_VIDEO_LANDSCAPE_URL ||
        ANDREW_THE_APOSTLE_MEDIA.videoLandscapeUrl,
      "ANDREW_VIDEO_LANDSCAPE_URL",
      "videoLandscapeUrl",
    ],
    [
      process.env.ANDREW_VIDEO_PORTRAIT_URL ||
        ANDREW_THE_APOSTLE_MEDIA.videoPortraitUrl,
      "ANDREW_VIDEO_PORTRAIT_URL",
      "videoPortraitUrl",
    ],
    [
      process.env.ANDREW_POSTER_PORTRAIT_URL ||
        ANDREW_THE_APOSTLE_MEDIA.posterPortraitUrl,
      "ANDREW_POSTER_PORTRAIT_URL",
      "posterPortraitUrl",
    ],
  ];

  const resolved = {};
  for (const [raw, envName, field] of specs) {
    const checked = finalMediaUrlOrRefuse(raw, envName);
    if (!checked.ok) return { ok: false, error: checked.error };
    if (bucketFromDownloadUrl(checked.value) !== SAINT_MEDIA_BUCKET) {
      return {
        ok: false,
        error: `${envName} must use bucket ${SAINT_MEDIA_BUCKET}`,
      };
    }
    const objectPath = storagePathFromDownloadUrl(checked.value);
    if (objectPath !== ANDREW_THE_APOSTLE_PATHS[field]) {
      return {
        ok: false,
        error: `${envName} must point at ${ANDREW_THE_APOSTLE_PATHS[field]}`,
      };
    }
    resolved[field] = checked.value;
  }
  return { ok: true, ...resolved };
}

const AMBROSE_ID = "ambrose";

/** Storage object paths for saints/ambrose (bucket: SAINT_MEDIA_BUCKET). */
const AMBROSE_PATHS = {
  videoLandscapeUrl: "Saints/2026-12-07-ambrose/landscape.mp4",
  videoPortraitUrl: "Saints/2026-12-07-ambrose/portrait.mp4",
  posterPortraitUrl: "Saints/2026-12-07-ambrose/poster.png",
};

/**
 * Download URLs for saints/ambrose.
 * This module is the only place these URLs are written. Env may override
 * with another https download URL; gs:// and PASTE are refused.
 */
const AMBROSE_MEDIA = {
  videoLandscapeUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-12-07-ambrose%2Flandscape.mp4?alt=media&token=384d3a6f-fb1b-4103-8ff2-e8e949310914",
  videoPortraitUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-12-07-ambrose%2Fportrait.mp4?alt=media&token=a2343478-6f99-4b66-88de-ef83ed23d924",
  posterPortraitUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-12-07-ambrose%2Fposter.png?alt=media&token=0038000d-cd02-401e-93d8-6a800ca2d7a3",
};

/**
 * St. Ambrose (saints/ambrose).
 * Defaults are the Console download URLs above. An env value, when set,
 * must already be https in SAINT_MEDIA_BUCKET.
 */
function readAmbroseMediaUrls() {
  const specs = [
    [
      process.env.AMBROSE_VIDEO_LANDSCAPE_URL || AMBROSE_MEDIA.videoLandscapeUrl,
      "AMBROSE_VIDEO_LANDSCAPE_URL",
      "videoLandscapeUrl",
    ],
    [
      process.env.AMBROSE_VIDEO_PORTRAIT_URL || AMBROSE_MEDIA.videoPortraitUrl,
      "AMBROSE_VIDEO_PORTRAIT_URL",
      "videoPortraitUrl",
    ],
    [
      process.env.AMBROSE_POSTER_PORTRAIT_URL || AMBROSE_MEDIA.posterPortraitUrl,
      "AMBROSE_POSTER_PORTRAIT_URL",
      "posterPortraitUrl",
    ],
  ];

  const resolved = {};
  for (const [raw, envName, field] of specs) {
    const checked = finalMediaUrlOrRefuse(raw, envName);
    if (!checked.ok) return { ok: false, error: checked.error };
    if (bucketFromDownloadUrl(checked.value) !== SAINT_MEDIA_BUCKET) {
      return {
        ok: false,
        error: `${envName} must use bucket ${SAINT_MEDIA_BUCKET}`,
      };
    }
    const objectPath = storagePathFromDownloadUrl(checked.value);
    if (objectPath !== AMBROSE_PATHS[field]) {
      return {
        ok: false,
        error: `${envName} must point at ${AMBROSE_PATHS[field]}`,
      };
    }
    resolved[field] = checked.value;
  }
  return { ok: true, ...resolved };
}

const JOHN_OF_THE_CROSS_ID = "john-of-the-cross";

/** Storage object paths for saints/john-of-the-cross (bucket: SAINT_MEDIA_BUCKET). */
const JOHN_OF_THE_CROSS_PATHS = {
  videoLandscapeUrl: "Saints/2026-12-14-john-of-the-cross/landscape.mp4",
  videoPortraitUrl: "Saints/2026-12-14-john-of-the-cross/portrait.mp4",
  posterPortraitUrl: "Saints/2026-12-14-john-of-the-cross/poster.png",
};

/**
 * Download URLs for saints/john-of-the-cross.
 * This module is the only place these URLs are written. Env may override
 * with another https download URL; gs:// and PASTE are refused.
 */
const JOHN_OF_THE_CROSS_MEDIA = {
  videoLandscapeUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-12-14-john-of-the-cross%2Flandscape.mp4?alt=media&token=eefcaa8f-4f42-4034-89e9-979d88460857",
  videoPortraitUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-12-14-john-of-the-cross%2Fportrait.mp4?alt=media&token=e4a046be-bd1c-4e8d-9374-e348ff8bf17f",
  posterPortraitUrl:
    "https://firebasestorage.googleapis.com/v0/b/wwjd-di-e36ce.firebasestorage.app/o/Saints%2F2026-12-14-john-of-the-cross%2Fposter.png?alt=media&token=a581e3de-3c26-4f87-bc0a-e44a9086b186",
};

/**
 * Saint John of the Cross (saints/john-of-the-cross).
 * Defaults are the Console download URLs above. An env value, when set,
 * must already be https in SAINT_MEDIA_BUCKET.
 */
function readJohnOfTheCrossMediaUrls() {
  const specs = [
    [
      process.env.JOHN_OF_THE_CROSS_VIDEO_LANDSCAPE_URL ||
        JOHN_OF_THE_CROSS_MEDIA.videoLandscapeUrl,
      "JOHN_OF_THE_CROSS_VIDEO_LANDSCAPE_URL",
      "videoLandscapeUrl",
    ],
    [
      process.env.JOHN_OF_THE_CROSS_VIDEO_PORTRAIT_URL ||
        JOHN_OF_THE_CROSS_MEDIA.videoPortraitUrl,
      "JOHN_OF_THE_CROSS_VIDEO_PORTRAIT_URL",
      "videoPortraitUrl",
    ],
    [
      process.env.JOHN_OF_THE_CROSS_POSTER_PORTRAIT_URL ||
        JOHN_OF_THE_CROSS_MEDIA.posterPortraitUrl,
      "JOHN_OF_THE_CROSS_POSTER_PORTRAIT_URL",
      "posterPortraitUrl",
    ],
  ];

  const resolved = {};
  for (const [raw, envName, field] of specs) {
    const checked = finalMediaUrlOrRefuse(raw, envName);
    if (!checked.ok) return { ok: false, error: checked.error };
    if (bucketFromDownloadUrl(checked.value) !== SAINT_MEDIA_BUCKET) {
      return {
        ok: false,
        error: `${envName} must use bucket ${SAINT_MEDIA_BUCKET}`,
      };
    }
    const objectPath = storagePathFromDownloadUrl(checked.value);
    if (objectPath !== JOHN_OF_THE_CROSS_PATHS[field]) {
      return {
        ok: false,
        error: `${envName} must point at ${JOHN_OF_THE_CROSS_PATHS[field]}`,
      };
    }
    resolved[field] = checked.value;
  }
  return { ok: true, ...resolved };
}

module.exports = {
  isValidFirestoreMediaUrl,
  finalMediaUrlOrRefuse,
  readFaustinaMediaUrls,
  readHolyArchangelsMediaUrls,
  readAndrewTheApostleMediaUrls,
  readAmbroseMediaUrls,
  readJohnOfTheCrossMediaUrls,
  resolveMediaInput,
  storagePathFromDownloadUrl,
  buildDownloadUrl,
  FAUSTINA_STORAGE,
  FIREBASE_STORAGE_PREFIX,
  DEFAULT_BUCKET,
  ANDREW_THE_APOSTLE_ID,
  AMBROSE_ID,
  JOHN_OF_THE_CROSS_ID,
  SAINT_MEDIA_BUCKET,
};
