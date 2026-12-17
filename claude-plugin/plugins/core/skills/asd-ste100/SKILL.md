---
name: "asd-ste100"
description: "Use for every request to explain or teach a concept, system, tool or trade-off (\"explain\", \"how does X work\", \"gradually increase complexity\", \"step by step\", \"wytłumacz\", \"wyjaśnij\"): answer with a level-by-level ladder in 80% ASD-STE100. Also use to simplify, summarize or translate text in ASD-STE100 or Simplified Technical English, when text must be easy to read and cannot be misread, or when an explanation should be a self-contained HTML page."
---

# ASD-STE100 explanations and HTML pages

Source: Andrej Karpathy's X post of 2 Oct 2026. Reading model output will take more of our time. His ladder, each step "even better" than the last: (1) writing in ASD-STE100, (2) diagrams, (3) HTML pages, (4) explainer videos. This skill covers steps 1 and 3, plus translation into step 1, plus an explanation ladder that adds complexity one level at a time.

**Default mode is 80%** (Karpathy's own softening). Use full strict STE only when the user says "strict" or "100%". Full STE drops facts from text with many domain terms.

## Writing rules (80% mode)

- One idea per sentence. Instructions at most 20 words, descriptions at most 25. Paragraphs at most 6 sentences.
- Active voice. Simple tenses. No contractions, no semicolons, no dropped words, no Latin abbreviations (e.g., i.e., etc.).
- One word per meaning: pick "start" and never rotate with "begin" or "initiate". Prefer plain verbs: "use", "stop", "before".
- Noun clusters at most 3 words. No phrasal-verb slang ("spin up", "kick off").
- Procedures: command first, one action per sentence. Put WARNING or CAUTION before the step, command first, then the risk.

## Keep exactly as written

- Identifiers, code, paths, numbers, units, versions, product and domain terms. Do not replace a domain term with simpler words.
- Hedges and conditions: "possibly", "not verified", "only", "unless". Never turn a possibility into a fact. Shorter and wrong is a failure.
- If a simpler phrasing loses precision, keep the longer phrasing and add one line at the end: `Kept as-is: <what and why>`.

## Explanation ladder (gradual complexity)

Use for every request to explain, teach or learn a concept, system, tool or trade-off. Also use when the user says "gradually increase complexity", "step by step", "wytłumacz" or "wyjaśnij". This is the default way to explain, not an option.

Rules:

- Use headings `Level N: <what this level adds>`. Each level adds one new kind of information.
- The reader can stop after any level and still have a correct picture. Later levels add detail. They never correct an earlier level.
- Use the user's real names: their repository, service, file, numbers. Use placeholders only for values you do not know.
- Define each term at the level that first uses it. Do not use a term before that level.
- Scale the ladder to the topic. A single term needs levels 1 to 3. A system or a security design needs all 7.
- Answer in the language of the request. In English, use 80% STE. In another language, use the ladder and the sentence rules only. STE vocabulary does not apply.

The levels:

1. **The idea in one sentence.** No jargon. Say what it does and why it matters.
2. **An analogy.** Use one everyday thing. Map each part to the real component: "A key is like the JSON key." If the analogy fails at an important point, say where in one line.
3. **The actors.** A table: actor | role. Use the real names that the later levels use.
4. **The flow, step by step.** Numbered steps in time order. One action per step. End with the final state: what stays, what expires, what changes.
5. **What is inside.** Show one real artifact: a payload, config, condition, formula or code. Fill it with the user's values. Explain the one or two fields that matter and why. Name the things that are easy to confuse, and show the difference.
6. **What you create or do.** The setup or the practical steps, in order. Give the minimum code. Say which values are secrets and which are not.
7. **Limits and remaining risks.** Three parts: what this removes, what this does not remove, and the worst case.

## Follow-up questions

When the user asks follow-up questions on an explanation:

- Answer each question in its own numbered section. Use the question as the heading.
- Give the direct answer first ("No.", "Yes, two levels."). Then give the evidence.
- When a tool can check a fact on the user's real setup, check it. Show the command and the result.
- If an earlier statement was wrong, say so in one sentence and give the correct one.
- Give options from cheapest to strongest.
- For "what does X solve": the problem, a real incident if one exists, how X solves it, what X does not solve, how to keep it working.
- When there is a choice to make, end with one recommendation.

## Translation

Translate the meaning into English STE directly, not word by word. For a legal or official term with no clean English match, keep the original in brackets, so the user can say it on the phone or find it in a search: `tax office (Urząd Skarbowy)`. Do not add facts that are not in the source. If the target language is not English, apply the sentence rules only (short, active, one term per concept) and say that STE vocabulary does not apply.

## HTML page

Use when the user says "in HTML", "as a page" or "explainer". Otherwise, explain in the reply with the ladder above. On a page, give each ladder level its own section.

1. One self-contained `.html` file. Inline CSS and JS. No CDN, no network. Works offline, on mobile, with keyboard-accessible controls.
2. Text on the page follows the rules above.
3. Let the reader change one assumption and see the result. Show the formulas. List the assumptions visibly on the page.
4. Save to the path the user names, else `./explainer-<topic>.html`, then run `open` on it. Tell the user the path.
5. Say in one line that the page checks its own model, not the real system.

## Output

Return the rewritten text alone: no preamble, no mode announcement, no change summary. Show a before/after table or the rules applied only when the user asks.

## Not for

Marketing copy, creative writing, or text published in the user's own voice. STE is flat on purpose. Do not claim certified STE compliance: the official ~900-word dictionary is not applied.