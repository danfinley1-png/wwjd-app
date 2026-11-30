/**
 * Merge validated Storage download URLs onto existing saints/{id} docs.
 * Holy Archangels: ARCHANGELS_VIDEO_LANDSCAPE_URL, ARCHANGELS_VIDEO_PORTRAIT_URL,
 * ARCHANGELS_POSTER_PORTRAIT_URL — or run seed_holy_archangels.js
 *
 * St. Andrew the Apostle uses the download URLs in feast_saint_media_urls.js.
 * Pass a document id to patch only that saint:
 *   node functions/scripts/patch_feast_saint_urls.js andrew-the-apostle
 */
const admin = require("firebase-admin");
const fs = require("fs");
const path = require("path");
const {
  isValidFirestoreMediaUrl,
  readHolyArchangelsMediaUrls,
  readAndrewTheApostleMediaUrls,
  ANDREW_THE_APOSTLE_ID,
} = require("./feast_saint_media_urls");
const { andrewTheApostleDoc } = require("./andrew_the_apostle_doc");

const DEFAULT_PROJECT_ID = "wwjd-di-e36ce";

function resolveProjectId() {
  if (process.env.GCLOUD_PROJECT) return process.env.GCLOUD_PROJECT;
  try {
    const raw = fs.readFileSync(
      path.join(__dirname, "..", "..", ".firebaserc"),
      "utf8"
    );
    return JSON.parse(raw)?.projects?.default || DEFAULT_PROJECT_ID;
  } catch (_) {
    return DEFAULT_PROJECT_ID;
  }
}

if (admin.apps.length === 0) {
  admin.initializeApp({ projectId: resolveProjectId() });
}

const db = admin.firestore();

function usable(url, name) {
  const r = isValidFirestoreMediaUrl(url, name);
  return r.ok ? r.value : null;
}

function requestedDocIds() {
  return process.argv
    .slice(2)
    .map((arg) => arg.trim())
    .filter((arg) => arg.length > 0 && !arg.startsWith("-"));
}

function wanted(id, only) {
  return only.length === 0 || only.includes(id);
}

async function patchAndrewTheApostle() {
  const media = readAndrewTheApostleMediaUrls();
  if (!media.ok) {
    console.error("Refusing saints/" + ANDREW_THE_APOSTLE_ID + ": " + media.error);
    process.exit(1);
  }

  const urls = {
    videoLandscapeUrl: media.videoLandscapeUrl,
    videoPortraitUrl: media.videoPortraitUrl,
    posterPortraitUrl: media.posterPortraitUrl,
  };
  const ref = db.collection("saints").doc(ANDREW_THE_APOSTLE_ID);
  const snap = await ref.get();
  if (!snap.exists) {
    await ref.set(andrewTheApostleDoc(media));
    console.log("Created saints/" + ANDREW_THE_APOSTLE_ID);
  } else {
    await ref.set(urls, { merge: true });
    console.log("Patched saints/" + ANDREW_THE_APOSTLE_ID);
  }

  const after = (await ref.get()).data() || {};
  let ok = true;
  for (const field of Object.keys(urls)) {
    const value = typeof after[field] === "string" ? after[field].trim() : "";
    const match = value === urls[field];
    console.log(field + ": " + (match ? "SET" : "NOT SET"));
    console.log(field + " value: " + value);
    if (!match) ok = false;
  }
  if (!ok) {
    console.error("saints/" + ANDREW_THE_APOSTLE_ID + " media fields were not confirmed.");
    process.exit(1);
  }
}

async function main() {
  const only = requestedDocIds();
  const known = [
    ANDREW_THE_APOSTLE_ID,
    "peter-claver",
    "pio-pietrelcina",
    "holy-archangels",
  ];
  const unknown = only.filter((id) => !known.includes(id));
  if (unknown.length > 0) {
    console.error("Unknown saint id: " + unknown.join(", "));
    console.error("Known ids: " + known.join(", "));
    process.exit(1);
  }

  let any = false;

  if (wanted(ANDREW_THE_APOSTLE_ID, only)) {
    await patchAndrewTheApostle();
    any = true;
  }

  if (wanted("peter-claver", only)) {
    const claverUpdate = {};
    const cp = usable(
      process.env.CLAVER_PORTRAIT_URL || process.env.CLaver_PORTRAIT_URL,
      "CLAVER_PORTRAIT_URL"
    );
    const cl = usable(
      process.env.CLAVER_LANDSCAPE_URL || process.env.CLaver_LANDSCAPE_URL,
      "CLAVER_LANDSCAPE_URL"
    );
    const cpo = usable(
      process.env.CLAVER_POSTER_URL || process.env.CLaver_POSTER_URL,
      "CLAVER_POSTER_URL"
    );
    if (cp) claverUpdate.videoPortraitUrl = cp;
    if (cl) claverUpdate.videoLandscapeUrl = cl;
    if (cpo) claverUpdate.posterPortraitUrl = cpo;
    if (Object.keys(claverUpdate).length > 0) {
      await db.collection("saints").doc("peter-claver").set(claverUpdate, { merge: true });
      console.log("Patched saints/peter-claver");
      any = true;
    }
  }

  if (wanted("pio-pietrelcina", only)) {
    const pioUpdate = {};
    const pp = usable(process.env.PIO_PORTRAIT_URL, "PIO_PORTRAIT_URL");
    const pl = usable(process.env.PIO_LANDSCAPE_URL, "PIO_LANDSCAPE_URL");
    const ppo = usable(process.env.PIO_POSTER_URL, "PIO_POSTER_URL");
    if (pp) pioUpdate.videoPortraitUrl = pp;
    if (pl) pioUpdate.videoLandscapeUrl = pl;
    if (ppo) pioUpdate.posterPortraitUrl = ppo;
    if (Object.keys(pioUpdate).length > 0) {
      await db.collection("saints").doc("pio-pietrelcina").set(pioUpdate, { merge: true });
      console.log("Patched saints/pio-pietrelcina");
      any = true;
    }
  }

  if (wanted("holy-archangels", only)) {
    const arch = await readHolyArchangelsMediaUrls(admin.storage());
    if (arch.ok) {
      const update = {
        videoLandscapeUrl: arch.videoLandscapeUrl,
        videoPortraitUrl: arch.videoPortraitUrl,
        posterPortraitUrl: arch.posterPortraitUrl,
      };
      await db.collection("saints").doc("holy-archangels").set(update, { merge: true });
      console.log("Patched saints/holy-archangels");
      console.log("videoLandscapeUrl:", update.videoLandscapeUrl);
      console.log("videoPortraitUrl:", update.videoPortraitUrl);
      console.log("posterPortraitUrl:", update.posterPortraitUrl);
      any = true;
    }
  }

  if (!any) {
    console.error("No valid https URLs in env. For Archangels use seed_holy_archangels.js");
    process.exit(1);
  }
  console.log("Done.");
}

main().catch((err) => {
  console.error(err.message || err);
  process.exit(1);
});
