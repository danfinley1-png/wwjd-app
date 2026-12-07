/**
 * Firestore shape for saints/ambrose.
 * Media URLs come from feast_saint_media_urls.js — do not paste them here.
 */

const AMBROSE_SUMMARY =
  "A Roman governor at Milan, Ambrose was acclaimed bishop in 374 while still unbaptized. He was baptized and consecrated eight days later, on December 7. He taught his people to sing the faith. He baptized Augustine at the Easter Vigil in 387. After the massacre at Thessalonica, he called Emperor Theodosius to public penance. Bishop and Doctor of the Church.";

const AMBROSE_QUOTE =
  "That man of God received me like a father. (Augustine, Confessions 5.13.23)";

function ambroseDoc(media) {
  return {
    slug: "ambrose",
    name: "St. Ambrose",
    feastMonth: 12,
    feastDay: 7,
    rank: "memorial",
    summary: AMBROSE_SUMMARY,
    quote: AMBROSE_QUOTE,
    patronage: "Milan, beekeepers, learners.",
    prayLine: "Saint Ambrose, pray for us.",
    videoPortraitUrl: media.videoPortraitUrl,
    videoLandscapeUrl: media.videoLandscapeUrl,
    posterPortraitUrl: media.posterPortraitUrl,
    posterLandscapeUrl: null,
    captions: [],
    published: true,
    sortDate: "2026-12-07",
  };
}

module.exports = {
  ambroseDoc,
  AMBROSE_SUMMARY,
  AMBROSE_QUOTE,
};
