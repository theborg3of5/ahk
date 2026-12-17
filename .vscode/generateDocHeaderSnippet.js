// Generates the "AHK doc header" VSCode snippet (regex transforms over TM_CURRENT_LINE) and tests it.
//   node generateDocHeaderSnippet.js           -> run tests (emulating VSCode's snippet transform logic) and print results
//   node generateDocHeaderSnippet.js --write   -> also write the snippet body into ahk.code-snippets (next to this script)
//
// Notes on VSCode snippet transforms (checked against VSCode 1.151's parser):
//  - Output is String.replace(regex, format); format supports $n and ${n:+text} (text only if group n is non-empty).
//    ${n:+text} can't nest other $n references, so every literal piece is made conditional on the name group, and each
//    regex ends in a catch-all alternative whose (empty) groups produce no output.
//  - Newlines produced by transforms are NOT auto-indented, so indentation is captured and output explicitly.
//  - Tabstops can't come from transform output, so each of the first SLOTS params gets its own transform, followed by a
//    static tabstop. Unused slots leave empty tabstops (VSCode doesn't skip those), costing an extra Tab each.
//  - Padding is done by threshold groups: for each width t, output a space if this param's width < t and some param's
//    width >= t. Width = name length + in/out length ("I"/"IO"), so the closing parens line up.
const fs = require("fs");

const SLOTS     = 3;  // Params that get their own tabstop. Params past this still get lines, just no tabstop.
const MAX_WIDTH = 30; // Widest (name + in/out) we'll pad out to.
// Line ending for newlines output by transforms. VSCode converts the snippet's static newlines to the file's EOL, but not
// ones from transforms - and it computes tabstop positions from the unconverted text, so each "\n" in a CRLF file shifts
// every later tabstop back a character. This repo's working copies are CRLF (core.autocrlf), so hardcode that.
const EOL = "\r\n";

const NC     = String.raw`[\w#@$*]`; // Name characters (including variadic *)
const NAME   = String.raw`[\w#@$]+\*?`;
const DEF    = String.raw`(?:"(?:[^"]|"")*"|\[[^\]]*\]|\{[^}]*\}|\([^)]*\)|[^,)\]"\[{(])*`; // Default value
const PARAM  = String.raw`\s*(?:ByRef\s+)?${NAME}(?:\s*:?=${DEF})?\s*`;
const PREFIX = String.raw`[ \t]*(?:(?!:=)[^(\[])*[(\[]`; // Everything through the opening paren/bracket (not a member's :=)
const END    = String.raw`\s*(?:,|[)\]][\s\S]*$)`;

// Width conditions, evaluated at the start of a param (before its leading whitespace).
const widthGE = t => String.raw`\s*(?:ByRef\s+${NC}{${Math.max(t - 2, 1)}}|(?!ByRef\s)${NC}{${t - 1}})`;
const widthLT = t => String.raw`\s*(?:${t - 3 >= 1 ? String.raw`ByRef\s+${NC}{1,${t - 3}}|` : ""}(?!ByRef\s)${NC}{1,${t - 2}})(?!${NC})`;
const existsGE = t => String.raw`^${PREFIX}(?:${PARAM},)*${widthGE(t)}`; // Must be evaluated at position 0

// Builds the regex + format for one param line: <pre> <pad groups> <post> <the param itself>.
// The indent group (captured by pre or post) is the first group in whichever of them has it.
function paramLine({ pre, preIndent, post, postIndent, padCondition, end, fallback, flags }) {
	let g = 0; let re = pre; const pads = [];
	let indent = preIndent ? ++g : 0;
	// Each pad group is wrapped in a lookahead, which JS treats as atomic - otherwise a failed match backtracks through
	// every combination of pad groups matching/not matching (2^28).
	for (let t = 3; t <= MAX_WIDTH; t++) { re += `(?=${padCondition(t)}(?=([\\s\\S]))|)`; pads.push(++g); }
	re += post;
	if (postIndent) indent = ++g;
	re += String.raw`\s*(?:(ByRef)\s+|)(${NAME})(?:\s*(:?=)${DEF}|(?=(\s*[,)\]])))${end}|${fallback}`;
	const [byRef, name, opt, req] = [++g, ++g, ++g, ++g];
	const fmt = `\${${name}:+${EOL}}$${indent}\${${name}:+;  }$${name}` + pads.map(p => `\${${p}:+ }`).join("")
		+ `\${${name}:+ (I}\${${byRef}:+O}\${${name}:+,}\${${opt}:+OPT}\${${req}:+REQ}\${${name}:+) - }`;
	return { re, fmt, flags };
}

// Slot k: a single match on the whole line, picking out the kth param. Pad conditions all look ahead from position 0.
function slot(k) {
	const skip = `(?:${PARAM},){${k - 1}}`;
	return paramLine({
		pre: "^", post: String.raw`([ \t]*)(?:(?!:=)[^(\[])*[(\[]${skip}`, postIndent: true,
		padCondition: t => `(?=${existsGE(t)})(?=^${PREFIX}${skip}${widthLT(t)})`,
		end: String.raw`\s*[,)\]][\s\S]*$`, fallback: String.raw`[\s\S]*`, flags: "", // Consume the rest of the line
	});
}

// Overflow: one match per param after the first SLOTS params (sticky, so matches must be contiguous). Pad conditions are
// evaluated at the param's position, with a lookbehind back to the line start for the "some param is this wide" part.
function overflow() {
	return paramLine({
		pre: String.raw`(?:^${PREFIX}(?:${PARAM},){${SLOTS}}|(?!^))(?<=^([ \t]*)\S[\s\S]*)`, preIndent: true, post: "",
		padCondition: t => `(?<=^(?=${existsGE(t).slice(1)})[\\s\\S]*)(?=${widthLT(t)})`,
		end: END, fallback: ".+", flags: "gy",
	});
}

const paramsHeader = { re: String.raw`^([ \t]*)((?:(?!:=)[^(\[])*[(\[]\s*(?:ByRef\s+)?[\w#@$][\s\S]*)|[\s\S]+`, fmt: `\${2:+${EOL}}$1\${2:+; PARAMETERS:}`, flags: "" };
const returns = { re: String.raw`^[ \t]*(?:(?:(?!:=)[^(\[])*:=.*|(?<=^([ \t]*))(.+))$`, fmt: `\${2:+${EOL}}$1\${2:+; RETURNS:        }`, flags: "" };

const tr = x => `\${TM_CURRENT_LINE/${x.re}/${x.fmt}/${x.flags}}`;
let line2 = "; DESCRIPTION:    $1" + tr(paramsHeader);
for (let k = 1; k <= SLOTS; k++) line2 += tr(slot(k)) + `$${k + 1}`;
line2 += tr(overflow()) + tr(returns) + "$0"; // RETURNS is the final tabstop, so there's no extra stop after the header
const body = [";---------", line2, ";---------", ""];

// ----- Emulation/testing -----
function emulate(text, line) {
	return text.replace(/\$\{TM_CURRENT_LINE\/(.*?)\/((?:\$\{\d+:\+[^}]*\}|\$\d+)*)\/(\w*)\}|\$(\d+)/gs, (m, re, f, flags, stop) => {
		if (stop) return `|${stop}|`;
		const r = new RegExp(re, flags);
		return line.replace(r, (...a) => f.replace(/\$\{(\d+):\+([^}]*)\}|\$(\d+)/g, (m, n1, t, n2) => n1 ? (a[n1] ? t : "") : (a[n2] || "")));
	});
}
const tests = [
	"\tconvertCoords(ByRef x, ByRef y, bounds := \"\") {",
	"\tgetDefLineParts(defLine, ByRef name := \"\", ByRef paramsAry := \"\") {",
	"\t\tstatic foo(a, b := [1, 2], c := {x: 1, y: \"a,b\"}, d := Max(1, 2), ByRef eeeeeeeeeeeee := \"q\"\"uo,te\", params*) {",
	"\tsimple() {",
	"\tstatic TabWidth := 4",
	"\tstatic x := foo(1)",
	"\tItem[key, ByRef idx := 0] {",
	"\tSomeProp {",
	"noIndent(x) {",
	"\tByRefFoo(ByRefThing) {",
];
for (const line of tests) {
	const indent = line.match(/^\s*/)[0];
	const t0 = Date.now();
	// VSCode joins static lines with the file's EOL (CRLF here). Tabstop positions are only right if every newline matches.
	const out = indent + body.map((l, i) => (i ? indent : "") + emulate(l, line)).join("\r\n") + line.trimStart();
	if (/(^|[^\r])\n|\r(?!\n)/.test(out)) throw new Error("Mixed line endings (tabstops would be misplaced) for: " + line);
	console.log(`=== ${JSON.stringify(line)} (${Date.now() - t0}ms)\n` + out.replace(/\r/g, "").replace(/\t/g, "→   "));
}
console.log(`\nLongest body line: ${line2.length} chars`);

if (process.argv[2] === "--write") {
	const file = require("path").join(__dirname, "ahk.code-snippets");
	const src = fs.readFileSync(file, "utf8");
	const fileEOL = src.includes("\r\n") ? "\r\n" : "\n";
	const json = JSON.stringify(body, null, "\t").replace(/\n/g, fileEOL + "\t\t");
	const bodyRe = /("AHK doc header": \{\s*"body": )\[[\s\S]*?\r?\n\t\t\]/;
	if (!bodyRe.test(src)) throw new Error("Couldn't find the AHK doc header body to replace");
	const updated = src.replace(bodyRe, (m, pre) => pre + json);
	fs.writeFileSync(file, updated);
	console.log("Wrote " + file);
}
