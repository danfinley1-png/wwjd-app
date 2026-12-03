/**
 * Firestore shape for saints/andrew-the-apostle.
 * Media URLs come from feast_saint_media_urls.js — do not paste them here.
 */

const ANDREW_SUMMARY =
  "A fisherman of Bethsaida and disciple of John the Baptist, Andrew was the first Apostle called by Jesus (John 1:35-40). He brought his brother Simon Peter to Jesus, saying \"We have found the Messiah\" (John 1:41). Tradition holds he preached around the Black Sea and in Greece and was martyred at Patras. Patron of Scotland, Greece, Russia, Ukraine and fishermen.";

const ANDREW_QUOTE =
  "Follow me, and I will make you fishers of men. (Matthew 4:19)";

function andrewTheApostleDoc(media) {
  return {
    slug: "andrew-the-apostle",
    name: "St. Andrew the Apostle",
    feastMonth: 11,
    feastDay: 30,
    rank: "feast",
    summary: ANDREW_SUMMARY,
    quote: ANDREW_QUOTE,
    patronage: "Scotland, Greece, Russia, Ukraine and fishermen.",
    prayLine: "St. Andrew the Apostle, pray for us.",
    videoPortraitUrl: media.videoPortraitUrl,
    videoLandscapeUrl: media.videoLandscapeUrl,
    posterPortraitUrl: media.posterPortraitUrl,
    posterLandscapeUrl: null,
    captions: [],
    published: true,
    sortDate: "2026-11-30",
  };
}

module.exports = {
  andrewTheApostleDoc,
  ANDREW_SUMMARY,
  ANDREW_QUOTE,
};
