# ProSciento Eligibility Screening Agent — Agentforce POC

This SFDX project deploys an Agentforce **Eligibility Screening Agent** that
helps ProSciento clinical recruiters quickly determine which active studies a
patient may qualify for, replacing the manual Excel-based decision tree
workflow.

> **Shareable starting point.** This repo is a working proof-of-concept intended
> as a foundation to build on — not a production package. Study criteria, the
> demo patient, and field mappings are all examples you can adapt. See
> [`DEMO.md`](DEMO.md) for a stakeholder demo script.

## Quick start

Requires the [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli)
and an org with **Health Cloud** + **Person Accounts** + **Agentforce** enabled
(an HLS Industry Demo Org works well).

```bash
# 1. Authenticate your org and set it as the default
sf org login web --alias YOUR_ORG_ALIAS
sf config set target-org YOUR_ORG_ALIAS

# 2. Deploy everything + seed the demo data + activate the agent
#    (full step-by-step is in "Redeploying / starting over" below)
```

Then jump to [**Redeploying / starting over**](#redeploying--starting-over) for the
exact deploy sequence, and [`DEMO.md`](DEMO.md) for the demo walkthrough.

## What's in the box

| Component | Path | Purpose |
|---|---|---|
| **Eligibility_Screening_Agent** (AiAuthoringBundle) | `force-app/main/default/aiAuthoringBundles/Eligibility_Screening_Agent/` | The Agentforce agent (Agent Script). Employee agent, single subagent that calls one Apex action. |
| **StudyEligibilityScreener** (Apex) | `force-app/main/default/classes/StudyEligibilityScreener.cls` | Invocable Apex that loads a patient's Health Cloud data, evaluates it against all active `Study__mdt` records and their `Study_Exclusion_Rule__mdt` children, and returns a markdown summary + structured per-study verdicts. 6/6 tests pass, 82% coverage. |
| **Study__mdt + Study_Exclusion_Rule__mdt** (Custom Metadata) | `force-app/main/default/objects/Study__mdt/`, `Study_Exclusion_Rule__mdt/`, `customMetadata/` | Two CMTs with 3 study records (Terns MAD T3, MBX MAD Part B, Regeneron RG1033 Part B) and 27 exclusion rules. Editable in Setup → Custom Metadata Types — no deploy needed to change criteria. |
| **Custom fields on Health Cloud objects** | `force-app/main/default/objects/<Object>/fields/` | ~22 custom fields added to Contact (person account person fields), CareObservation, DiagnosticSummary, MedicationRequest, HealthCondition, PatientMedicalProcedure, AllergyIntolerance, CareProgram, and CampaignMember to capture the criteria the recruiter Excel tracks. |
| **ProSciento_Eligibility_Screener** (PermissionSet) | `force-app/main/default/permissionsets/` | Grants read on all Health Cloud objects + the custom fields + execute on the Apex class. Assign to the recruiter user and to the Einstein Agent User. |
| **Seed script** | `scripts/apex/seed-alex-martinez.apex` | Anonymous Apex to seed the demo patient "Alex Martinez" with all the records described in the POC spec. Idempotent — safe to re-run. |

## Demo flow

1. Recruiter opens the **Alex Martinez** Person Account record (created by the seed script).
2. Clicks the **Agentforce** icon in the corner.
3. Types: *"Which studies is Alex Martinez eligible for? Their Account Id is `<paste Alex's Account Id>`."* (the seed script prints Alex's Id when it runs; or grab it from the record URL)
4. The agent calls `StudyEligibilityScreener.screen()` and renders the markdown response.

Expected output (matches the POC spec):

- ⚠️ **Terns MAD T3** — Needs Recruiter Verification (statin restriction with PI)
- ❌ **MBX MAD Part B** — Disqualified (Atorvastatin within 3-month window + Metformin not discontinued ≥6mo)
- ✅ **Regeneron RG1033 Part B** — Needs Recruiter Verification (statin myalgia + protein supplements)

Plus 3 data gaps the recruiter must verify verbally (blood/plasma donation, smoking frequency, cannabis frequency).

## Org-specific adaptations (vs original POC spec)

This POC was built against an **HLS Industry Demo Org** (Health Cloud enabled, Person Accounts on). A few field paths from the spec didn't exist out of the box; documented swaps:

| Spec field | What we used | Why |
|---|---|---|
| `CareObservation.PatientId` | `CareObservation.ObservedSubjectId` | The org's CareObservation uses the FHIR-style ObservedSubjectId field. |
| `DiagnosticSummary.Status = 'HbA1c'` | Added new `DiagnosticSummary.Test_Type__c = 'HbA1c'`; Status='Completed' | The standard `Status` picklist is restricted to Active/Completed/Entered-in-error/Intended/Stopped. We introduced `Test_Type__c` to label the diagnostic. |
| `MedicationRequest` direct insert | Now requires `Type` picklist + `MedicationId` lookup to `Medication` | The org enforces required `Type` and a parent Medication record. The seed script creates lightweight Medication records "Metformin (Demo)" and "Atorvastatin (Demo)" to satisfy this. |
| Person account fields like `AgeCalc__pc` | Created the underlying `__c` fields on Contact | `__pc` fields are automatically created on Account by the platform when the matching `__c` field exists on Contact. |
| `Account.Gender__pc` | Skipped (namespaced versions already exist) | The org already has `HealthCloudGA__Gender__pc` and `vlocity_ins__Gender__pc`. Not necessary for eligibility logic. |

## Action design decision

The POC spec called for 6 separate Agent Actions (Get Demographics, Get Vitals, Get Medications, Get History, Get Prior Studies, Get Distance). I chose to consolidate them into **one** `ScreenPatientForStudies` Apex action. Rationale:

- All 6 are read operations sourced from the same patient — calling them as 6 separate LLM-orchestrated tool calls adds latency and gives the LLM more chances to fabricate or misread results.
- The Apex class internally has 1 selector method per data type (effectively 6 logical actions), but it serves the LLM as a single structured deliverable.
- The agent's job is to **present** the result, not assemble eligibility logic from primitive data — this is far more reliable.
- Trade-off: the agent is less "agentic"-looking. If the demo audience wants to see the LLM reasoning across multiple tools, the screener can be split later without changing the underlying logic.

## Editing study criteria after deploy

All study criteria live in Custom Metadata. To change a threshold or add an exclusion:

1. In Setup, open **Custom Metadata Types → Study → Manage Records → Terns MAD T3 (or your study)**.
2. Edit and save. The next agent invocation reads the new values immediately — no deploy required.

To add a brand-new study, copy `force-app/main/default/customMetadata/Study.Terns_MAD_T3.md-meta.xml`, change the values, and deploy via `sf project deploy start --metadata "CustomMetadata:Study.YourNew_Study"`.

## Redeploying / starting over

```bash
# Set target org (use your own org's username or alias)
sf config set target-org YOUR_ORG_ALIAS

# Deploy in dependency order:
sf project deploy start --source-dir force-app/main/default/objects --json
sf project deploy start --source-dir force-app/main/default/customMetadata --json
sf project deploy start --source-dir force-app/main/default/classes \
    --tests StudyEligibilityScreenerTest --test-level RunSpecifiedTests --json
sf project deploy start --source-dir force-app/main/default/permissionsets --json
sf project deploy start --metadata AiAuthoringBundle:Eligibility_Screening_Agent --json

# Assign perm set to your user
sf org assign permset --name ProSciento_Eligibility_Screener

# Seed Alex Martinez
sf apex run --file scripts/apex/seed-alex-martinez.apex

# Publish + activate the agent
sf agent publish authoring-bundle --json --api-name Eligibility_Screening_Agent
sf agent activate --json --api-name Eligibility_Screening_Agent

# Verify
sf apex run --file scripts/apex/run-screening-on-alex.apex
```

## What's NOT in the POC

- A study configuration UI (criteria live in CMT, editable in Setup).
- Smoking-frequency, cannabis-frequency, blood-donation tracking (flagged as data gaps for the recruiter to ask verbally — surfaced by the agent at the end of every response).
- An Einstein Agent User (the org's running user serves the agent in `--use-live-actions` mode; for production deployment you'd create a dedicated agent user and grant it the `ProSciento_Eligibility_Screener` perm set).

## Files of interest

- `force-app/main/default/aiAuthoringBundles/Eligibility_Screening_Agent/Eligibility_Screening_Agent.agent` — Agent Script source.
- `force-app/main/default/classes/StudyEligibilityScreener.cls` — Core eligibility engine.
- `scripts/apex/seed-alex-martinez.apex` — Demo data.
- `scripts/apex/run-screening-on-alex.apex` — End-to-end smoke test.
- `reference/TEST Studies Decision Tree_May2026.xlsx` — Original recruiter Excel (source of truth for criteria).
