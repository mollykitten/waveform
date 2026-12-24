/// Letters and digits as plain ranges for a [RegExp] class.
///
/// `\p{L}` means the same, but such a pattern takes the engine up to 0.1 s to
/// compile on first use. A few dozen of them froze the app for seconds.
library;

const latin =
    r'A-Za-z\u00AA\u00BA\u00C0-\u00D6\u00D8-\u00F6\u00F8-\u02AF'
    r'\u1E00-\u1EFF';

/// Other scripts, with the marks that stand inside their words.
const notLatin =
    r'\u0370-\u1DFF\u1F00-\u1FFF\u2C00-\u2DFF\u3005-\u3007'
    r'\u3040-\u30FA\u30FC-\uA4CF\uA500-\uD7FF\uF900-\uFDCF\uFDF0-\uFDFB'
    r'\uFE70-\uFEFC\uFF66-\uFFDC\u{20000}-\u{3FFFF}';
const letters = '$latin$notLatin';

const digits =
    r'0-9\u00B2\u00B3\u00B9\u00BC-\u00BE\u2070-\u2089\u2150-\u2189'
    r'\u2460-\u249B';

/// Accents that follow a letter.
const accents =
    r'\u0300-\u036F\u0483-\u0489\u1AB0-\u1AFF\u1DC0-\u1DFF'
    r'\u20D0-\u20FF\uFE20-\uFE2F';

/// Emoji, arrows, stars and the like.
const symbols =
    r'\u00A6\u00A9\u00AE\u00B0\u2100-\u214F\u2190-\u2211\u2213-\u245F'
    r'\u24EA-\u2BFF\uA9C1\uA9C2\u{1F000}-\u{1FAFF}';
