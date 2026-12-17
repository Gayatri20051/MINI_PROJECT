/*
 * ENGINE 2: LOGIC AND RULES ENGINE  (single file: rules + sample data + demo)
 * Run the demo with:  node engine2_logic_and_rules.js
 * Based on SRS section 2.3 (Business Rules / Scoring Rules), FR-03, FR-04, FR-11, FR-13, NFR-10.
 * This file contains every rule that decides:
 *   RULE 1  - which internships are allowed (mandatory filters, closed deadline)
 *   RULE 2  - which internships are duplicates
 *   RULE 3  - how the match score is calculated (weights, missing data, 0-100 scale)
 *   RULE 4  - in what order the results are shown (sorting and tie-break)
 */

// ---------- Helper functions ----------
const low = (s) => String(s || '').toLowerCase().trim();
const tokens = (t) => low(t).split(/[^a-z0-9+#.]+/).filter((x) => x.length > 1);
const daysFromNow = (d) => {
  if (d === null || d === undefined || String(d).trim() === '') return null;
  const ms = new Date(d).getTime();
  if (Number.isNaN(ms)) return null;
  return Math.round((ms - Date.now()) / 864e5);
};

// ---------- RULE 3: Score weights (total = 100, as in the SRS) ----------
const WEIGHTS = { skill: 40, role: 20, location: 15, mode: 10, duration: 10, fresh: 5 };

// ---------- RULE 1: Is this internship allowed to appear? ----------
function isAllowed(it, q) {
  const dl = daysFromNow(it.deadline);
  if (dl !== null && dl < 0) return false;                  // deadline has passed
  const skillsArr = Array.isArray(it.skills) ? it.skills : [];
  const words = tokens(q.keyword);
  if (words.length) {                                          // keyword must match something
    const text = low([it.title, it.company, it.category, skillsArr.join(' '), it.description].join(' '));
    if (!words.some((w) => text.includes(w))) return false;
  }
  if (q.role) {
    const roleFilter = low(q.role);
    const titleAndCat = low((it.title || '') + ' ' + (it.category || ''));
    if (!titleAndCat.includes(roleFilter)) return false;
  }
  if (q.strict) {                                              // mandatory filters (exact match only)
    if (q.location && low(it.location) !== low(q.location)) return false;
    if (q.mode && low(it.mode) !== low(q.mode)) return false;
    if (q.duration && Number(it.durationMonths) !== Number(q.duration)) return false;
    if (q.skill) {
      const targetSkill = low(q.skill);
      if (!skillsArr.some((s) => low(s) === targetSkill)) return false;
    }
  }
  return true;
}

// ---------- RULE 2: Duplicate check (same title + company + location) ----------
function duplicateKey(it) {
  return low((it.title || '') + '|' + (it.company || '') + '|' + (it.location || ''));
}

// ---------- RULE 3: Score one internship (0 to 100) ----------
// Each component gets a value from 0 to 1. A component with missing data is skipped,
// and the score is scaled over the components that apply (SRS: "normalize the score").
function scoreOne(it, q) {
  const v = {};
  const skillsArr = Array.isArray(it.skills) ? it.skills : [];
  const qSkills = Array.isArray(q.skills) ? q.skills.map(low).filter(Boolean) : [];

  // Role: keyword/role found in title/category = full match, found elsewhere = half match
  const roleQuery = [q.keyword, q.role].filter(Boolean).join(' ');
  const words = tokens(roleQuery);
  if (words.length) {
    let s = 0;
    words.forEach((w) => {
      if (low(it.title).includes(w) || low(it.category).includes(w)) s += 1;
      else if (low([it.company, skillsArr.join(' '), it.description].join(' ')).includes(w)) s += 0.5;
    });
    v.role = s / words.length;
  }

  // Skills: share of the internship's required skills that the student has
  if (qSkills.length && skillsArr.length) {
    v.skill = skillsArr.filter((s) => qSkills.includes(low(s))).length / skillsArr.length;
  }

  // Location: same city = 1, remote job for a different city = 0.6, otherwise 0
  if (q.location) {
    if (it.location && low(it.location) === low(q.location)) v.location = 1;
    else if (low(it.mode) === 'remote') v.location = 0.6;
    else if (it.location) v.location = 0;
  }

  // Work mode: same = 1, different = 0 (skip when listing work mode is missing)
  if (q.mode && it.mode) v.mode = low(it.mode) === low(q.mode) ? 1 : 0;

  // Duration: exact = 1, loses one third for every month of difference (skip when missing)
  if (q.duration && Number(it.durationMonths) > 0) {
    v.duration = Math.max(0, 1 - Math.abs(Number(it.durationMonths) - Number(q.duration)) / 3);
  }

  // Freshness: recently posted (up to 45 days) + closing soon (within 14 days) gets a bonus
  const age = daysFromNow(it.posted);
  const dl = daysFromNow(it.deadline);
  if (age !== null || dl !== null) {
    const recencyPart = age !== null ? Math.max(0, 1 - Math.abs(age) / 45) * 0.5 : 0.25;
    const deadlinePart = dl !== null ? (dl <= 14 ? 0.5 : 0.25) : 0.25;
    v.fresh = recencyPart + deadlinePart;
  }

  const used = Object.keys(v);
  const total = used.reduce((a, k) => a + WEIGHTS[k], 0);
  if (!total) return { score: 0, parts: [] };
  const parts = used.map((k) => ({ name: k, value: v[k], weight: WEIGHTS[k], points: (v[k] * WEIGHTS[k] / total) * 100 }));
  const score = parts.reduce((a, p) => a + p.points, 0);
  return { score: Math.round(score * 100) / 100, parts };
}

// ---------- RULE 4: Order of the results ----------
// Default: highest score first. If two have the same score, the nearest deadline comes first.
function compare(sort) {
  const effDays = (x) => (x.daysLeft === null || x.daysLeft === undefined ? Number.MAX_SAFE_INTEGER : x.daysLeft);
  return (a, b) => {
    if (sort === 'deadline') return effDays(a) - effDays(b) || b.score - a.score;
    if (sort === 'new') return new Date(b.posted || 0) - new Date(a.posted || 0) || b.score - a.score;
    if (sort === 'stipend') return (b.stipend || 0) - (a.stipend || 0) || b.score - a.score;
    if (sort === 'duration') return (a.durationMonths || Number.MAX_SAFE_INTEGER) - (b.durationMonths || Number.MAX_SAFE_INTEGER) || b.score - a.score;
    return b.score - a.score || effDays(a) - effDays(b);
  };
}




// =====================================================================
// DATA STRUCTURE BUILT BY HAND: MAX-HEAP (PRIORITY QUEUE)  -- Engine 2 (Data Structures & Programming)
//
// WHY A HEAP? Ranking means "give me the best internship first".
//  - A heap always keeps the best item at the top, so we can take results one by one.
//  - To show only the top N results, a heap needs about n + N*log(n) steps,
//    which is faster than sorting the whole list when N is small.
//  - Our tie-break rule (same score -> nearest deadline) fits in one comparison function.
// HOW IT WORKS: items are stored in an array. For the item at index i:
//    parent = (i-1)/2,  left child = 2i+1,  right child = 2i+2.
//    push(): add at the end, then move UP while it is better than its parent.
//    pop() : take the top, move the last item to the top, then move it DOWN.
// =====================================================================
class RankingHeap {
  constructor(isBetter) { this.items = []; this.isBetter = isBetter; } // isBetter(a, b) = a should come before b
  size() { return this.items.length; }

  push(x) {
    const a = this.items;
    a.push(x);
    let i = a.length - 1;
    while (i > 0) {                                  // move up
      const parent = Math.floor((i - 1) / 2);
      if (!this.isBetter(a[i], a[parent])) break;
      [a[i], a[parent]] = [a[parent], a[i]];
      i = parent;
    }
  }

  pop() {
    const a = this.items;
    if (!a.length) return undefined;
    const top = a[0];
    const last = a.pop();
    if (a.length) {
      a[0] = last;
      let i = 0;
      while (true) {                                  // move down
        const l = 2 * i + 1, r = 2 * i + 2;
        let best = i;
        if (l < a.length && this.isBetter(a[l], a[best])) best = l;
        if (r < a.length && this.isBetter(a[r], a[best])) best = r;
        if (best === i) break;
        [a[i], a[best]] = [a[best], a[i]];
        i = best;
      }
    }
    return top;
  }
}

// RULE 4 in use: returns the results in ranked order (best first), optionally only the top `limit`.
function rankResults(list, sort, limit) {
  const cmp = compare(sort);
  const heap = new RankingHeap((a, b) => cmp(a, b) < 0);
  list.forEach((x) => heap.push(x));
  const out = [];
  while (heap.size() && out.length < (limit || list.length)) out.push(heap.pop());
  return out;
}

// Full Engine 2 pipeline: deduplicate -> Rule 1 filter -> Rule 3 score -> Rule 4 RankingHeap sort
function evaluateAndRank(records, q, limit) {
  const query = Object.assign({ keyword: '', role: '', skills: [], skill: '', location: '', mode: '', duration: 0, strict: false, sort: 'score' }, q || {});
  const seen = new Set();
  const list = [];
  let duplicatesRemoved = 0;
  let rejectedCount = 0;

  for (const it of (records || [])) {
    const key = duplicateKey(it);
    if (seen.has(key)) { duplicatesRemoved++; continue; }
    seen.add(key);
    if (!isAllowed(it, query)) { rejectedCount++; continue; }
    list.push(Object.assign({}, it, { daysLeft: daysFromNow(it.deadline) }, scoreOne(it, query)));
  }

  return {
    results: rankResults(list, query.sort, limit),
    duplicatesRemoved,
    rejectedCount
  };
}

// ---------- Sample internship records (used only for the demo) ----------
const data = [
 {
  "id": 1,
  "title": "Python Developer Intern",
  "company": "Gridline",
  "category": "Backend Development",
  "location": "Bengaluru",
  "mode": "Hybrid",
  "durationMonths": 2,
  "skills": [
   "Python",
   "Git",
   "SQL",
   "REST"
  ],
  "stipend": "Rs 10,000/month",
  "posted": "2026-11-18",
  "deadline": "2026-12-10",
  "url": "https://example.com/gridline",
  "description": "Automate data pipelines and build small internal APIs."
 },
 {
  "id": 2,
  "title": "Java Developer Intern",
  "company": "Kalpa Systems",
  "category": "Backend Development",
  "location": "Hubballi",
  "mode": "On-site",
  "durationMonths": 3,
  "skills": [
   "Java",
   "SQL",
   "Git"
  ],
  "stipend": "Rs 8,000/month",
  "posted": "2026-11-15",
  "deadline": "2026-12-08",
  "url": "https://example.com/kalpa",
  "description": "Work on Java modules for an operations dashboard."
 },
 {
  "id": 3,
  "title": "Web Development Intern",
  "company": "Pixelforge",
  "category": "Web Development",
  "location": "Bengaluru",
  "mode": "Hybrid",
  "durationMonths": 3,
  "skills": [
   "HTML",
   "CSS",
   "JavaScript",
   "React"
  ],
  "stipend": "Rs 15,000/month",
  "posted": "2026-11-22",
  "deadline": "2026-12-20",
  "url": "https://example.com/pixelforge",
  "description": "Build responsive interface components and fix accessibility issues."
 },
 {
  "id": 4,
  "title": "Python Developer Intern",
  "company": "Nimbus Labs",
  "category": "Backend Development",
  "location": "Remote",
  "mode": "Remote",
  "durationMonths": 6,
  "skills": [
   "Python",
   "Java",
   "C++",
   "Git"
  ],
  "stipend": "Rs 20,000/month",
  "posted": "2026-11-20",
  "deadline": "2026-12-25",
  "url": "https://example.com/nimbus",
  "description": "Write scripts and services for a logistics platform."
 },
 {
  "id": 5,
  "title": "Data Analyst Intern",
  "company": "Insightly",
  "category": "Data Analytics",
  "location": "Pune",
  "mode": "Hybrid",
  "durationMonths": 4,
  "skills": [
   "Python",
   "SQL",
   "Excel",
   "Statistics"
  ],
  "stipend": "Rs 12,000/month",
  "posted": "2026-11-24",
  "deadline": "2027-01-05",
  "url": "https://example.com/insightly",
  "description": "Clean datasets, build reports and present findings."
 },
 {
  "id": 6,
  "title": "Machine Learning Intern",
  "company": "Vidya AI",
  "category": "Machine Learning",
  "location": "Bengaluru",
  "mode": "On-site",
  "durationMonths": 6,
  "skills": [
   "Python",
   "Machine Learning",
   "Statistics"
  ],
  "stipend": "Rs 25,000/month",
  "posted": "2026-11-10",
  "deadline": "2026-12-02",
  "url": "https://example.com/vidya",
  "description": "Prototype classification models and document experiments."
 },
 {
  "id": 7,
  "title": "Android App Intern",
  "company": "Tarang Mobile",
  "category": "Mobile Development",
  "location": "Hyderabad",
  "mode": "Hybrid",
  "durationMonths": 4,
  "skills": [
   "Java",
   "Kotlin",
   "Git"
  ],
  "stipend": "Rs 14,000/month",
  "posted": "2026-11-17",
  "deadline": "2026-12-12",
  "url": "https://example.com/tarang",
  "description": "Build screens and local storage for a consumer app."
 },
 {
  "id": 8,
  "title": "C++ Software Intern",
  "company": "Embedix",
  "category": "Embedded Software",
  "location": "Hubballi",
  "mode": "On-site",
  "durationMonths": 3,
  "skills": [
   "C++",
   "C",
   "Git"
  ],
  "stipend": "Rs 9,000/month",
  "posted": "2026-11-19",
  "deadline": "2026-12-18",
  "url": "https://example.com/embedix",
  "description": "Write and test C++ modules for device firmware tools."
 },
 {
  "id": 9,
  "title": "Full Stack Intern",
  "company": "CodeNest",
  "category": "Web Development",
  "location": "Remote",
  "mode": "Remote",
  "durationMonths": 3,
  "skills": [
   "JavaScript",
   "React",
   "Node.js",
   "SQL"
  ],
  "stipend": "",
  "posted": "2026-11-21",
  "deadline": "2027-01-10",
  "url": "https://example.com/codenest",
  "description": "Contribute to features across a React and Node.js product."
 },
 {
  "id": 10,
  "title": "Software Testing Intern",
  "company": "Qualix",
  "category": "Quality Assurance",
  "location": "Hubballi",
  "mode": "On-site",
  "durationMonths": 2,
  "skills": [
   "Testing",
   "SQL",
   "Git"
  ],
  "stipend": "Rs 6,000/month",
  "posted": "2026-11-05",
  "deadline": "2026-12-01",
  "url": "",
  "description": "Write manual test cases and automate regression checks."
 },
 {
  "id": 11,
  "title": "Python Developer Intern",
  "company": "Gridline",
  "category": "Backend Development",
  "location": "Bengaluru",
  "mode": "Hybrid",
  "durationMonths": 2,
  "skills": [
   "Python",
   "Git",
   "SQL",
   "REST"
  ],
  "stipend": "Rs 10,000/month",
  "posted": "2026-11-01",
  "deadline": "2026-12-10",
  "url": "https://example.com/gridline-copy",
  "description": "Duplicate of record 1 (shows duplicate handling)."
 },
 {
  "id": 12,
  "title": "Content Writing Intern",
  "company": "Wordsmith",
  "category": "Marketing",
  "location": "",
  "mode": "Remote",
  "durationMonths": 1,
  "skills": [
   "Content Writing",
   "SEO"
  ],
  "stipend": "",
  "posted": "2026-11-02",
  "deadline": "2026-11-15",
  "url": "https://example.com/ws",
  "description": "Closed listing (deadline passed) - should never appear."
 }
];

const Engine2Exports = { WEIGHTS, isAllowed, duplicateKey, scoreOne, compare, rankResults, evaluateAndRank, RankingHeap, daysFromNow, low };
if (typeof module !== 'undefined' && module.exports) {
  module.exports = Engine2Exports;
}
if (typeof window !== 'undefined') {
  window.Engine2 = Engine2Exports;
}

// ---------- DEMO: runs only when you type  node engine2_logic_and_rules.js ----------
if (typeof require !== 'undefined' && typeof module !== 'undefined' && require.main === module) {
  
  function run(title, q) {
    const seen = new Set();
    const list = [];
    let duplicates = 0, rejected = 0;
  
    for (const it of data) {
      const key = duplicateKey(it);                 // RULE 2: duplicates
      if (seen.has(key)) { duplicates++; continue; }
      seen.add(key);
      if (!isAllowed(it, q)) { rejected++; continue; } // RULE 1: allowed or not
      list.push({ ...it, daysLeft: daysFromNow(it.deadline), ...scoreOne(it, q) }); // RULE 3: score
    }
    const ranked = rankResults(list, q.sort);                // RULE 4: ordering using our hand-built heap
    const check = list.slice().sort(compare(q.sort));         // built-in sort, used ONLY to check our heap
    const same = ranked.every((x, i) => x.id === check[i].id);
    list.length = 0; ranked.forEach((x) => list.push(x));
  
    console.log('\n==========================================');
    console.log(title);
    console.log('Input:', JSON.stringify({ keyword: q.keyword, skills: q.skills, location: q.location, mode: q.mode, duration: q.duration, strict: q.strict }));
    console.log('Duplicates removed:', duplicates, '| Rejected by rules (closed deadline / filters / keyword):', rejected);
    console.log('------------------------------------------');
    list.forEach((x, i) => {
      console.log((i + 1) + '. ' + x.title + ' - ' + x.company + '  => Score: ' + x.score + '%  (closes in ' + x.daysLeft + ' days)');
      console.log('     ' + x.parts.map((p) => p.name + ' ' + Math.round(p.value * 100) + '%').join(' | '));
    });
    if (!list.length) console.log('No internships match.');
    console.log('Heap order matches the check: ' + same);
  }
  
  const base = { keyword: '', skills: [], location: '', mode: '', duration: 0, strict: false, sort: 'score' };
  
  run('TEST 1: Student with skills python, java, c++', { ...base, keyword: 'python', skills: ['python', 'java', 'c++'] });
  run('TEST 2: Remote only (mandatory filter, exact match)', { ...base, keyword: 'developer', skills: ['python'], mode: 'Remote', strict: true });
  run('TEST 3: Same search, but filters used only as preferences', { ...base, keyword: 'developer', skills: ['python'], mode: 'Remote', strict: false });
  run('TEST 4: Sorted by nearest deadline', { ...base, keyword: 'intern', sort: 'deadline' });
  run('TEST 5: Keyword that matches nothing', { ...base, keyword: 'zzzz' });
  
  console.log('\nWeights used (total 100):', JSON.stringify(WEIGHTS));
  
}
