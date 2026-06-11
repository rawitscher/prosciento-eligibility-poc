# Demo Flow — Eligibility Screening Agent

A lightweight script for walking a stakeholder through this build. Two parts:
**(1) how teams would use it**, and **(2) how the build works**.

---

## Part 1: How your teams would use this

> The story: replace the manual Excel decision-tree that recruiters use to figure
> out which studies a patient fits.

**The setup (1 sentence):**
"Today, when a potential participant comes in, recruiters cross-reference their chart
against a multi-tab Excel decision tree — one column per study, dozens of exclusion
rules. It's slow and easy to get wrong. Here's that same judgment, built into Salesforce."

**The walkthrough:**

1. **Open the patient.** Pull up **Alex Martinez's** record. "This is a real patient
   record — demographics, vitals, meds, conditions, all in Health Cloud."
2. **One click.** On the **AI Eligibility Screening** card, click **"Screen for
   Eligibility."** "Instead of checking every study by hand, we evaluate the patient
   against *every active study at once*."
3. **Read the punchline.** The best-match banner appears: *"Best match: Terns MAD T3 —
   88% fit."* "Immediately, the recruiter knows where to focus."
4. **Scan the scorecards.** Ranked cards — Terns (88%), Regeneron (62%), MBX
   (disqualified). "Each study gets a confidence score and a breakdown: what passed,
   what needs a human to verify, and any hard blockers."
5. **The human-in-the-loop moment.** Point at the **Data Gaps** footer. "It's honest
   about what Salesforce *doesn't* know — blood donation, smoking frequency — and tells
   the recruiter to confirm those verbally. We augment the recruiter, not replace them."
6. **(Optional) The agent.** Open the **Agentforce** panel and ask *"Which studies does
   Alex qualify for?"* "Same intelligence, conversational."

**The "so what":** "Minutes of manual cross-referencing → one click. Fewer mis-screens,
faster enrollment, and the criteria live in Salesforce where your team controls them."

---

## Part 2: How the build works

> Technical-but-accessible — for the admin/architect in the room.

**One breath:** "It's a single Apex screening engine, surfaced two ways — a Lightning
card and an Agentforce agent — with all the study criteria stored as editable config,
not code."

1. **Criteria live in Custom Metadata** (`Study__mdt` + `Study_Exclusion_Rule__mdt`).
   "3 studies, 27 exclusion rules today. Your team edits thresholds or adds a study in
   **Setup → Custom Metadata** — no code, no deploy. That Excel becomes living config."
2. **One Apex engine does the thinking** (`StudyEligibilityScreener`). "It pulls the
   patient's Health Cloud data, evaluates it against every active study's rules, and
   returns a ranked verdict with a confidence score. One reliable, testable place for
   the logic — not scattered across the AI."
3. **Two front doors, same brain:** the Lightning card (`eligibilityScreening` LWC) and
   the Agentforce agent both consume identical output, so they can never disagree.
4. **Why one action, not many?** "We deliberately had the agent call *one* screening
   action rather than six granular ones. The AI's job is to *present* a trustworthy
   result, not assemble medical eligibility logic on the fly."

**The trust angle (closer):** "All the clinical logic is deterministic Apex with unit
tests — auditable and reliable. The AI layer is just presentation. In a regulated space,
that separation is the whole point."

---

### Suggested timing (~5 min)

| Segment | Time |
|---|---|
| Part 1 — the recruiter story + live click | ~3 min |
| Part 2 — architecture + trust angle | ~2 min |

### Pre-demo checklist

- Hard-refresh the patient record page (Cmd+Shift+R) and click the button once before
  you start, so the card is warm and you've confirmed it renders.
- Have the Agentforce panel ready as your optional "wow."
