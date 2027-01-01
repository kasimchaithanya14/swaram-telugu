/**
 * Telugu Unicode <-> Latin phonetic transliteration engine.
 * Enables cross-script search such as "బుట్ట బొమ్మ" <-> "Butta Bomma".
 */

const TELUGU_VOWELS: Record<string, string> = {
  'అ': 'a',
  'ఆ': 'aa',
  'ఇ': 'i',
  'ఈ': 'ee',
  'ఉ': 'u',
  'ఊ': 'oo',
  'ఋ': 'ru',
  'ౠ': 'ruu',
  'ఎ': 'e',
  'ఏ': 'e',
  'ఐ': 'ai',
  'ఒ': 'o',
  'ఓ': 'o',
  'ఔ': 'au',
};

const TELUGU_MATRAS: Record<string, string> = {
  'ా': 'aa',
  'ి': 'i',
  'ీ': 'ee',
  'ు': 'u',
  'ూ': 'oo',
  'ృ': 'ru',
  'ౄ': 'ruu',
  'ె': 'e',
  'ే': 'e',
  'ై': 'ai',
  'ొ': 'o',
  'ో': 'o',
  'ౌ': 'au',
};

const TELUGU_CONSONANTS: Record<string, string> = {
  'క': 'k',
  'ఖ': 'kh',
  'గ': 'g',
  'ఘ': 'gh',
  'ఙ': 'ng',
  'చ': 'ch',
  'ఛ': 'chh',
  'జ': 'j',
  'ఝ': 'jh',
  'ఞ': 'ny',
  'ట': 't',
  'ఠ': 'th',
  'డ': 'd',
  'ఢ': 'dh',
  'ణ': 'n',
  'త': 't',
  'థ': 'th',
  'ద': 'd',
  'ధ': 'dh',
  'న': 'n',
  'ప': 'p',
  'ఫ': 'ph',
  'బ': 'b',
  'భ': 'bh',
  'మ': 'm',
  'య': 'y',
  'ర': 'r',
  'ఱ': 'r',
  'ల': 'l',
  'ళ': 'l',
  'వ': 'v',
  'శ': 'sh',
  'ష': 'sh',
  'స': 's',
  'హ': 'h',
  'క్ష': 'ksh',
  'జ్ఞ': 'gn',
};

const VIRAMA = '్';
const ANUSVARA = 'ం';
const VISARGA = 'ః';

// Curated popular Telugu phrases/titles dictionary for ultra-accurate reverse hints
const TELUGU_QUERY_ALIASES: Record<string, string[]> = {
  'బుట్ట బొమ్మ': ['butta bomma', 'buttabomma'],
  'నాటు నాటు': ['naatu naatu', 'natu natu'],
  'సామజవరగమన': ['samajavaragamana'],
  'అలా వైకుంఠపురములో': ['ala vaikunthapurramuloo'],
  'రాములో రాముల': ['ramuloo ramulaa', 'ramulo ramula'],
  'ఇంకేం ఇంకేం': ['inkem inkem', 'inkem inkem inkem kaavaale'],
  'శ్రీవల్లి': ['srivalli'],
  'ఊ అంటావా': ['oo antava', 'oo antava mawa'],
  'పుష్ప': ['pushpa'],
  'బాహుబలి': ['baahubali', 'bahubali'],
  'అర్జున్ రెడ్డి': ['arjun reddy'],
  'సీతా రామం': ['sita ramam'],
  'చిరునవ్వు': ['chirunavvu'],
  'ప్రేమ': ['prema'],
  'తెలుగు': ['telugu'],
  'భక్తి': ['bhakti', 'devotional'],
  'పాటలు': ['songs', 'patalu'],
  'మెలోడీ': ['melody'],
  'జానపద': ['folk', 'janapada'],
  'ఎస్పీ బాలు': ['sp balasubrahmanyam', 'spb'],
  'ఇళయరాజా': ['ilaiyaraaja', 'ilayaraja'],
  'దేవి శ్రీ ప్రసాద్': ['devi sri prasad', 'dsp'],
  'కీరవాణి': ['mm keeravani', 'keeravani'],
  'తమన్': ['thaman', 'ss thaman'],
  'సిద్ శ్రీరామ్': ['sid sriram'],
  'చిత్ర': ['ks chithra', 'chitra'],
  'శ్రేయా ఘోషాల్': ['shreya ghoshal'],
  'అర్జిత్': ['arijit'],
};

export function containsTelugu(input: string): boolean {
  return /[\u0C00-\u0C7F]/.test(input);
}

/**
 * Transliterates Telugu Unicode text into clean Latin phonetic text.
 */
export function teluguToLatin(input: string): string {
  if (!input || !containsTelugu(input)) return input;

  let result = '';
  const chars = Array.from(input);
  for (let i = 0; i < chars.length; i++) {
    const ch = chars[i];
    const next = chars[i + 1];

    if (TELUGU_VOWELS[ch]) {
      result += TELUGU_VOWELS[ch];
      continue;
    }

    if (TELUGU_CONSONANTS[ch]) {
      result += TELUGU_CONSONANTS[ch];
      if (next === VIRAMA) {
        i++; // skip virama (halant), suppress inherent 'a'
      } else if (next && TELUGU_MATRAS[next]) {
        result += TELUGU_MATRAS[next];
        i++;
      } else if (next === ANUSVARA) {
        result += 'am';
        i++;
      } else if (next === VISARGA) {
        result += 'ah';
        i++;
      } else if (next && next !== ' ' && !/[.,!?\-]/.test(next)) {
        result += 'a';
      } else {
        // Word-final consonant in Telugu usually carries inherent 'a' unless specified
        result += 'a';
      }
      continue;
    }

    if (TELUGU_MATRAS[ch]) {
      result += TELUGU_MATRAS[ch];
    } else if (ch === ANUSVARA) {
      result += 'm';
    } else if (ch === VISARGA) {
      result += 'h';
    } else if (ch === VIRAMA) {
      // handled alongside consonant
    } else {
      result += ch;
    }
  }

  return result.replace(/\s+/g, ' ').trim();
}

/**
 * Normalizes Latin/transliterated text for fuzzy cross-provider matching.
 * Example: "Butta Bomma", "buttabomma", "బుట్ట బొమ్మ" -> similar normalized tokens.
 */
export function normalizePhonetic(input: string): string {
  const latin = containsTelugu(input) ? teluguToLatin(input) : input;
  return latin
    .toLowerCase()
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .replace(/\(.*?\)/g, ' ')
    .replace(/\[.*?\]/g, ' ')
    .replace(/feat\.?|ft\.?/g, ' ')
    .replace(/[^a-z0-9\s]/g, ' ')
    .replace(/aa/g, 'a')
    .replace(/ee/g, 'i')
    .replace(/oo/g, 'u')
    .replace(/ii/g, 'i')
    .replace(/uu/g, 'u')
    .replace(/bh/g, 'b')
    .replace(/dh/g, 'd')
    .replace(/gh/g, 'g')
    .replace(/jh/g, 'j')
    .replace(/kh/g, 'k')
    .replace(/ph/g, 'p')
    .replace(/th/g, 't')
    .replace(/sh/g, 's')
    .replace(/chh/g, 'ch')
    .replace(/w/g, 'v')
    .replace(/([a-z])\1+/g, '$1')
    .replace(/\s+/g, ' ')
    .trim();
}

/**
 * Generates expanded search variants (original, transliterated Latin, aliases).
 */
export function expandSearchQuery(rawQuery: string): {
  original: string;
  latinQuery: string;
  normalized: string;
  isTelugu: boolean;
  aliases: string[];
} {
  const original = rawQuery.trim();
  const isTelugu = containsTelugu(original);
  const aliases = new Set<string>();

  if (isTelugu) {
    const trimmed = original.replace(/\s+/g, ' ');
    for (const [te, latins] of Object.entries(TELUGU_QUERY_ALIASES)) {
      if (trimmed.includes(te) || te.includes(trimmed)) {
        latins.forEach((l) => aliases.add(l));
      }
    }
    const translit = teluguToLatin(trimmed);
    if (translit) aliases.add(translit);
    const latinQuery = aliases.size > 0 ? Array.from(aliases)[0] : translit;
    return {
      original,
      latinQuery,
      normalized: normalizePhonetic(latinQuery),
      isTelugu,
      aliases: Array.from(aliases),
    };
  }

  const lower = original.toLowerCase();
  for (const [te, latins] of Object.entries(TELUGU_QUERY_ALIASES)) {
    if (latins.some((l) => lower.includes(l) || l.includes(lower))) {
      aliases.add(te);
      latins.forEach((l) => aliases.add(l));
    }
  }

  return {
    original,
    latinQuery: original,
    normalized: normalizePhonetic(original),
    isTelugu,
    aliases: Array.from(aliases),
  };
}
