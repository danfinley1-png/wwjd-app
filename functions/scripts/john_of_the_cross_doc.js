/**
 * Firestore shape for saints/john-of-the-cross.
 * Media URLs come from feast_saint_media_urls.js — do not paste them here.
 */

const JOHN_OF_THE_CROSS_SUMMARY =
  "Born poor in Fontiveros, Spain, in 1542, John was a young Carmelite priest when he met Saint Teresa of Ávila in 1567 and with her began the reform of the Carmelite friars. In 1577 opposing Carmelites seized him and imprisoned him in Toledo, where in nine months in a cell the size of a closet he composed the Spiritual Canticle. Freed in August 1578, he guided souls in Andalusia and wrote The Dark Night and The Living Flame of Love. He died at Úbeda on December 14, 1591, and was declared a Doctor of the Church in 1926. Priest and Doctor of the Church.";

const JOHN_OF_THE_CROSS_QUOTE =
  "Where there is no love, put love, and you will find love. (Letter of 6 July 1591 to M. María de la Encarnación)";

function johnOfTheCrossDoc(media) {
  return {
    slug: "john-of-the-cross",
    name: "Saint John of the Cross",
    feastMonth: 12,
    feastDay: 14,
    rank: "memorial",
    summary: JOHN_OF_THE_CROSS_SUMMARY,
    quote: JOHN_OF_THE_CROSS_QUOTE,
    patronage: "Mystics, contemplatives, Spanish poets.",
    prayLine: "Saint John of the Cross, pray for us.",
    videoPortraitUrl: media.videoPortraitUrl,
    videoLandscapeUrl: media.videoLandscapeUrl,
    posterPortraitUrl: media.posterPortraitUrl,
    posterLandscapeUrl: null,
    captions: [],
    published: true,
    sortDate: "2026-12-14",
  };
}

module.exports = {
  johnOfTheCrossDoc,
  JOHN_OF_THE_CROSS_SUMMARY,
  JOHN_OF_THE_CROSS_QUOTE,
};
