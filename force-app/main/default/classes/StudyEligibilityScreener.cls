/**
 * Screens a single patient (Person Account) for eligibility against all active studies
 * defined in Study__mdt. Returns a structured, narratable result that the Agentforce
 * Eligibility Screening Agent presents to the recruiter.
 *
 * Single-action design: the agent passes a patientId, this class does ALL the data
 * fetching and rule evaluation, and returns a human-formatted markdown summary plus
 * structured per-study verdicts. This is more reliable than asking the LLM to
 * assemble eligibility logic across many granular actions.
 */
public with sharing class StudyEligibilityScreener {

    // Per the spec: blood/plasma donation, smoking frequency, and cannabis frequency
    // are not tracked in Salesforce. These are surfaced as data gaps for the recruiter.
    @TestVisible
    private static final List<String> DATA_GAPS = new List<String>{
        'Blood/plasma donation history (not tracked in Salesforce)',
        'Smoking/nicotine use frequency (not fully tracked)',
        'Cannabis/THC use frequency (not tracked)'
    };

    // ============================================================================
    // INVOCABLE ENTRY POINT (Agentforce Action)
    // ============================================================================

    public class ScreenRequest {
        @InvocableVariable(required=true label='Patient (Person Account) Id'
            description='The Person Account Id of the patient to screen')
        public String patientId;
    }

    public class ScreenResponse {
        @InvocableVariable(label='Patient Name') public String patientName;
        @InvocableVariable(label='Summary (markdown)'
            description='Markdown-formatted eligibility summary for the recruiter')
        public String summaryMarkdown;
        @InvocableVariable(label='Verdicts (JSON)'
            description='Structured per-study verdicts as JSON for downstream use')
        public String verdictsJson;
        @InvocableVariable(label='Success') public Boolean isSuccess;
        @InvocableVariable(label='Error Message') public String errorMessage;
    }

    @InvocableMethod(
        label='Screen Patient for Study Eligibility'
        description='Given a Person Account Id, evaluates the patient against all active clinical studies and returns a ranked eligibility summary.'
        category='ProSciento'
    )
    public static List<ScreenResponse> screen(List<ScreenRequest> requests) {
        List<ScreenResponse> responses = new List<ScreenResponse>();
        for (ScreenRequest req : requests) {
            ScreenResponse resp = new ScreenResponse();
            try {
                resp = screenOne(req.patientId);
                resp.isSuccess = true;
            } catch (Exception e) {
                resp.isSuccess = false;
                resp.errorMessage = e.getTypeName() + ': ' + e.getMessage();
                resp.summaryMarkdown = '⚠️ Could not complete eligibility screening: ' + e.getMessage();
            }
            responses.add(resp);
        }
        return responses;
    }

    // ============================================================================
    // CORE SCREENING LOGIC
    // ============================================================================

    @TestVisible
    private static ScreenResponse screenOne(String patientId) {
        if (String.isBlank(patientId)) {
            throw new ScreeningException('patientId is required.');
        }

        PatientSnapshot snap = loadPatientSnapshot(patientId);
        List<Study__mdt> studies = activeStudies();
        Map<String, List<Study_Exclusion_Rule__mdt>> rulesByStudy = rulesByStudy();

        List<StudyVerdict> verdicts = new List<StudyVerdict>();
        for (Study__mdt s : studies) {
            List<Study_Exclusion_Rule__mdt> rules = rulesByStudy.containsKey(s.DeveloperName)
                ? rulesByStudy.get(s.DeveloperName)
                : new List<Study_Exclusion_Rule__mdt>();
            verdicts.add(evaluateStudy(s, rules, snap));
        }

        ScreenResponse resp = new ScreenResponse();
        resp.patientName = snap.patientName;
        resp.summaryMarkdown = renderMarkdown(snap, verdicts);
        resp.verdictsJson = JSON.serialize(verdicts);
        return resp;
    }

    @TestVisible
    private static StudyVerdict evaluateStudy(
        Study__mdt study,
        List<Study_Exclusion_Rule__mdt> rules,
        PatientSnapshot snap
    ) {
        StudyVerdict v = new StudyVerdict();
        v.studyCode = study.Study_Code__c;
        v.studyName = study.Study_Name__c;
        v.passes = new List<String>();
        v.warnings = new List<String>();
        v.disqualifiers = new List<String>();

        // ----- Age -----
        if (snap.age == null) {
            v.warnings.add('Age not on record — recruiter to verify');
        } else if (snap.age >= study.Min_Age__c && snap.age <= study.Max_Age__c) {
            v.passes.add('Age ' + snap.age + ': within range (' + (Integer)study.Min_Age__c.intValue() + '–' + (Integer)study.Max_Age__c.intValue() + ')');
        } else {
            v.disqualifiers.add('Age ' + snap.age + ' outside required range (' + (Integer)study.Min_Age__c.intValue() + '–' + (Integer)study.Max_Age__c.intValue() + ')');
        }

        // ----- BMI -----
        if (snap.bmi == null) {
            v.warnings.add('BMI not on record — recruiter to verify');
        } else if (snap.bmi >= study.Min_BMI__c && snap.bmi <= study.Max_BMI__c) {
            v.passes.add('BMI ' + snap.bmi + ': within range (' + study.Min_BMI__c + '–' + study.Max_BMI__c + ')');
        } else {
            v.disqualifiers.add('BMI ' + snap.bmi + ' outside required range (' + study.Min_BMI__c + '–' + study.Max_BMI__c + ')');
        }

        // ----- HbA1c -----
        if (study.Requires_HbA1c__c == true) {
            if (snap.hba1c == null) {
                v.warnings.add('HbA1c not on record — recruiter to obtain');
            } else if (snap.hba1c >= study.Min_HbA1c__c && snap.hba1c <= study.Max_HbA1c__c) {
                v.passes.add('HbA1c ' + snap.hba1c + '%: within range (' + study.Min_HbA1c__c + '–' + study.Max_HbA1c__c + '%)');
            } else {
                v.disqualifiers.add('HbA1c ' + snap.hba1c + '% outside required range (' + study.Min_HbA1c__c + '–' + study.Max_HbA1c__c + '%)');
            }
        }

        // ----- Distance -----
        if (snap.distanceMiles == null) {
            v.warnings.add('Distance from site not on record');
        } else if (study.Max_Distance_Miles__c == null || snap.distanceMiles <= study.Max_Distance_Miles__c) {
            v.passes.add('Distance from site: ' + snap.distanceMiles + ' miles');
        } else {
            v.disqualifiers.add('Distance from site ' + snap.distanceMiles + ' mi exceeds max ' + study.Max_Distance_Miles__c + ' mi');
        }

        // ----- Smoking -----
        if (study.Excludes_Smoking__c == true) {
            if (snap.hasSmokingCondition) {
                v.disqualifiers.add('Active smoking condition on record');
            } else {
                v.passes.add('No smoking condition on record');
            }
        }

        // ----- THC / Marijuana -----
        if (study.Excludes_THC__c == true) {
            if (snap.usesTHC) {
                v.disqualifiers.add('Cannabis/THC use indicated on patient record');
            } else {
                v.passes.add('No cannabis/THC use indicated');
            }
        }

        // ----- Major surgery window -----
        if (study.Excludes_Major_Surgery_Months__c != null && study.Excludes_Major_Surgery_Months__c > 0) {
            Date cutoff = Date.today().addDays((Integer)(-30 * study.Excludes_Major_Surgery_Months__c.intValue()));
            Boolean hasRecent = false;
            for (PatientMedicalProcedure pmp : snap.procedures) {
                if (pmp.StartDate != null && pmp.StartDate.date() >= cutoff) { hasRecent = true; break; }
            }
            if (hasRecent) {
                v.disqualifiers.add('Major procedure within last ' + (Integer)study.Excludes_Major_Surgery_Months__c.intValue() + ' months');
            } else {
                v.passes.add('No major procedure within last ' + (Integer)study.Excludes_Major_Surgery_Months__c.intValue() + ' months');
            }
        }

        // ----- Exclusion rules (meds, conditions, etc) -----
        for (Study_Exclusion_Rule__mdt rule : rules) {
            evaluateRule(rule, snap, v);
        }

        // Roll up status
        if (!v.disqualifiers.isEmpty()) {
            v.status = 'Disqualified';
            v.statusIcon = '❌';
        } else if (!v.warnings.isEmpty()) {
            v.status = 'Needs Recruiter Verification';
            v.statusIcon = '⚠️';
        } else {
            v.status = 'Likely Eligible';
            v.statusIcon = '✅';
        }

        // Match score: a hard disqualifier zeroes confidence; otherwise weight
        // passes against unresolved verification items so each study reads as a
        // single at-a-glance confidence number for the recruiter.
        Integer passCount = v.passes.size();
        Integer warnCount = v.warnings.size();
        Integer dqCount = v.disqualifiers.size();
        if (dqCount > 0) {
            v.matchScore = 0;
        } else {
            Decimal denom = passCount + warnCount;
            // No criteria evaluated at all → treat as needs-info rather than 100%.
            v.matchScore = (denom == 0)
                ? 50
                : (Integer)((passCount / denom) * 100).round();
        }
        return v;
    }

    @TestVisible
    private static void evaluateRule(
        Study_Exclusion_Rule__mdt rule,
        PatientSnapshot snap,
        StudyVerdict v
    ) {
        String cat = rule.Category__c;
        String mv = (rule.Match_Value__c == null) ? '' : rule.Match_Value__c.toLowerCase();
        String mt = String.isBlank(rule.Match_Type__c) ? 'Equals' : rule.Match_Type__c;

        if (cat == 'Medication Generic' || cat == 'Medication Class') {
            for (MedicationRequest m : snap.activeMedications) {
                String haystack = (cat == 'Medication Generic')
                    ? blankSafe(m.Medication_Generic_Name__c).toLowerCase()
                    : blankSafe(m.Medication_Class__c).toLowerCase();
                if (!textMatches(haystack, mv, mt)) continue;

                // Hit. Now apply window logic.
                // Semantics: Status='Active' means the patient is currently taking this med (no end date or end date in future).
                // "EXCLUDED within X days" means the patient must NOT have taken the med in the last X days.
                // Therefore: if Active=true → patient IS taking it now → IS within window → rule fires.
                // If Status != Active and we have an end date, we check whether endDate >= today - lookback.
                Boolean ruleTriggered = true;
                String medLabel = (m.Medication_Name__c != null ? m.Medication_Name__c + ' (' + blankSafe(m.Medication_Generic_Name__c) + ')' : blankSafe(m.Medication_Generic_Name__c));

                if (rule.Lookback_Days__c != null && rule.Lookback_Days__c > 0) {
                    if (m.Status == 'Active') {
                        ruleTriggered = true; // currently taking → within ANY lookback window
                    } else {
                        // Inactive: rule fires only if it was discontinued within the lookback window (recent enough to still be excluded)
                        Date cutoff = Date.today().addDays(-rule.Lookback_Days__c.intValue());
                        Date startD = m.StartDate__c;
                        if (startD == null) {
                            ruleTriggered = true;
                        } else if (startD < cutoff) {
                            ruleTriggered = false;
                        }
                    }
                }
                if (rule.Stability_Days__c != null && rule.Stability_Days__c > 0) {
                    // Stability semantics depend on action:
                    //   - Disqualify: must have been DISCONTINUED for >= Stability_Days__c. If still Active → fire.
                    //   - Needs Verification: must have been ON the med for >= Stability_Days__c (i.e., stable use).
                    //     If currently active and on it long enough, the verification note still applies.
                    if (rule.Action__c == 'Disqualify') {
                        if (m.Status == 'Active') {
                            ruleTriggered = true;
                        } else {
                            // Need an end date to know how long ago they stopped. Assume the StartDate is when they began;
                            // without a tracked end date, conservatively require verification.
                            // For simplicity in POC: if not Active, treat as discontinued recently enough to be safe → not disqualified.
                            ruleTriggered = false;
                        }
                    } else if (rule.Action__c == 'Needs Verification') {
                        Date startD = m.StartDate__c;
                        if (startD == null) {
                            ruleTriggered = true; // missing data → verify
                        } else {
                            Integer daysOn = startD.daysBetween(Date.today());
                            // Always emit verification (stable enough or not — recruiter decides), but only if Active
                            ruleTriggered = (m.Status == 'Active');
                        }
                    }
                }

                if (ruleTriggered) {
                    String msg = medLabel + ': ' + rule.Reason__c;
                    if (rule.Action__c == 'Disqualify') v.disqualifiers.add(msg);
                    else if (rule.Action__c == 'Needs Verification') v.warnings.add(msg);
                }
            }
        } else if (cat == 'Condition') {
            for (HealthCondition c : snap.conditions) {
                String nm = blankSafe(c.Condition_Name__c).toLowerCase();
                if (textMatches(nm, mv, mt)) {
                    String msg = c.Condition_Name__c + ': ' + rule.Reason__c;
                    if (rule.Action__c == 'Disqualify') v.disqualifiers.add(msg);
                    else if (rule.Action__c == 'Needs Verification') v.warnings.add(msg);
                }
            }
        } else if (cat == 'Other') {
            // Pure verification prompts (no data check) — always emit
            if (rule.Action__c == 'Needs Verification') {
                v.warnings.add(rule.Reason__c);
            }
        }
    }

    // ============================================================================
    // DATA LOADING
    // ============================================================================

    public class PatientSnapshot {
        public Id patientId;
        public String patientName;
        public Decimal age;
        public Decimal bmi;
        public Decimal hba1c;
        public Date hba1cTestDate;
        public Boolean hasSmokingCondition = false;
        public Boolean usesTHC = false;
        public Decimal distanceMiles;
        public List<MedicationRequest> activeMedications = new List<MedicationRequest>();
        public List<HealthCondition> conditions = new List<HealthCondition>();
        public List<PatientMedicalProcedure> procedures = new List<PatientMedicalProcedure>();
        public List<AllergyIntolerance> allergies = new List<AllergyIntolerance>();
        public List<CareProgramEnrollee> priorStudies = new List<CareProgramEnrollee>();
    }

    @TestVisible
    private static PatientSnapshot loadPatientSnapshot(String patientId) {
        PatientSnapshot s = new PatientSnapshot();
        s.patientId = (Id)patientId;

        List<Account> accts = [
            SELECT Id, Name, IsPersonAccount, AgeCalc__pc, Ilicit_Drug_Use__pc,
                   Ilicit_Drug_Use_Options__pc
            FROM Account
            WHERE Id = :s.patientId
            WITH USER_MODE
            LIMIT 1
        ];
        if (accts.isEmpty()) {
            throw new ScreeningException('Patient (Account) not found: ' + patientId);
        }
        Account a = accts[0];
        s.patientName = a.Name;
        s.age = a.AgeCalc__pc;
        if (a.Ilicit_Drug_Use__pc == 'Yes' && a.Ilicit_Drug_Use_Options__pc != null
            && a.Ilicit_Drug_Use_Options__pc.toLowerCase().contains('thc')) {
            s.usesTHC = true;
        }

        // BMI from active CareObservation
        // Note: in this Health Cloud org, CareObservation links to the patient via ObservedSubjectId, not PatientId.
        List<CareObservation> bmis = [
            SELECT Id, NumericValue, Active__c
            FROM CareObservation
            WHERE Name = 'BMI' AND Active__c = true AND ObservedSubjectId = :s.patientId
            WITH USER_MODE
            ORDER BY EffectiveDateTime DESC NULLS LAST
            LIMIT 1
        ];
        if (!bmis.isEmpty() && bmis[0].NumericValue != null) {
            s.bmi = bmis[0].NumericValue;
        }

        // HbA1c from most recent DiagnosticSummary
        // Note: in this Health Cloud org, the standard DiagnosticSummary.Status picklist is
        // restricted to Active/Completed/etc — it cannot store "HbA1c". So we use a custom
        // Test_Type__c text field to flag the diagnostic type.
        List<DiagnosticSummary> hbs = [
            SELECT Id, Value__c, TestDate__c
            FROM DiagnosticSummary
            WHERE Test_Type__c = 'HbA1c' AND PatientId = :s.patientId
            WITH USER_MODE
            ORDER BY TestDate__c DESC NULLS LAST
            LIMIT 1
        ];
        if (!hbs.isEmpty()) {
            s.hba1c = hbs[0].Value__c;
            s.hba1cTestDate = hbs[0].TestDate__c;
        }

        // Active medications
        s.activeMedications = [
            SELECT Id, Medication_Generic_Name__c, Medication_Name__c,
                   Medication_Class__c, StartDate__c, Status
            FROM MedicationRequest
            WHERE PatientId = :s.patientId AND Status = 'Active'
            WITH USER_MODE
        ];

        // Conditions
        s.conditions = [
            SELECT Id, Condition_Name__c, OnsetStartDateTime__c, ConditionStatus
            FROM HealthCondition
            WHERE PatientId = :s.patientId
            WITH USER_MODE
        ];
        for (HealthCondition c : s.conditions) {
            if (c.Condition_Name__c != null
                && c.Condition_Name__c.toLowerCase().contains('smoking')
                && (c.ConditionStatus == 'Active' || c.ConditionStatus == null)) {
                s.hasSmokingCondition = true;
            }
        }

        // Procedures
        s.procedures = [
            SELECT Id, Medical_Procedure_Name__c, StartDate, EndDate, Status
            FROM PatientMedicalProcedure
            WHERE PatientId = :s.patientId
            WITH USER_MODE
        ];

        // Allergies
        s.allergies = [
            SELECT Id, Allergy_Name__c, OnsetStartDateTime, Status
            FROM AllergyIntolerance
            WHERE PatientId = :s.patientId
            WITH USER_MODE
        ];

        // Prior study participation
        s.priorStudies = [
            SELECT Id, Status, CreatedDate,
                   CareProgram.Name, CareProgram.Study_Type__c
            FROM CareProgramEnrollee
            WHERE AccountId = :s.patientId
            WITH USER_MODE
        ];

        // Distance from site (from CampaignMember)
        List<CampaignMember> cms = [
            SELECT Id, Distance_from_Site_Miles__c, Study_Name__c
            FROM CampaignMember
            WHERE ContactId IN (SELECT PersonContactId FROM Account WHERE Id = :s.patientId)
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        if (!cms.isEmpty() && cms[0].Distance_from_Site_Miles__c != null) {
            s.distanceMiles = cms[0].Distance_from_Site_Miles__c;
        }

        return s;
    }

    // ============================================================================
    // CMT ACCESS
    // ============================================================================

    @TestVisible
    private static List<Study__mdt> activeStudies() {
        List<Study__mdt> all = Study__mdt.getAll().values();
        List<Study__mdt> active = new List<Study__mdt>();
        for (Study__mdt s : all) {
            if (s.Active__c == true) active.add(s);
        }
        active.sort(new StudyNameComparator());
        return active;
    }

    @TestVisible
    private static Map<String, List<Study_Exclusion_Rule__mdt>> rulesByStudy() {
        Map<String, List<Study_Exclusion_Rule__mdt>> result = new Map<String, List<Study_Exclusion_Rule__mdt>>();
        // CMT relationship returns the related Study__mdt; we need its DeveloperName.
        // Query with relationship traversal so we can group.
        List<Study_Exclusion_Rule__mdt> rules = [
            SELECT Id, DeveloperName, Category__c, Match_Value__c, Match_Type__c,
                   Lookback_Days__c, Stability_Days__c, Action__c, Reason__c,
                   Study__r.DeveloperName
            FROM Study_Exclusion_Rule__mdt
        ];
        for (Study_Exclusion_Rule__mdt r : rules) {
            String key = (r.Study__r != null) ? r.Study__r.DeveloperName : null;
            if (key == null) continue;
            if (!result.containsKey(key)) result.put(key, new List<Study_Exclusion_Rule__mdt>());
            result.get(key).add(r);
        }
        return result;
    }

    // ============================================================================
    // RENDERING
    // ============================================================================

    @TestVisible
    private static String renderMarkdown(PatientSnapshot snap, List<StudyVerdict> verdicts) {
        // Rank best-fit first so the demo reads top-to-bottom as a story.
        List<StudyVerdict> ranked = verdicts.clone();
        ranked.sort(new VerdictRankComparator());

        Integer eligibleCount = 0, verifyCount = 0, dqCount = 0;
        for (StudyVerdict v : ranked) {
            if (v.disqualifiers.isEmpty() && v.warnings.isEmpty()) eligibleCount++;
            else if (v.disqualifiers.isEmpty()) verifyCount++;
            else dqCount++;
        }

        String out = '# 🔬 Eligibility Screening — ' + snap.patientName + '\n\n';

        // ---- Recommendation banner: the punchline up top ----
        if (!ranked.isEmpty()) {
            StudyVerdict top = ranked[0];
            if (top.disqualifiers.isEmpty()) {
                out += '> 🏆 **Best match: ' + top.studyName + '** — ' + top.matchScore
                    + '% fit (' + top.status + ')\n\n';
            } else {
                out += '> ⚠️ **No clear match yet** — every active study has at least one blocker. '
                    + 'See details below.\n\n';
            }
        }

        // ---- Portfolio scorecard ----
        out += '**Across ' + ranked.size() + ' active studies:**  '
            + '✅ ' + eligibleCount + ' eligible  ·  '
            + '⚠️ ' + verifyCount + ' to verify  ·  '
            + '❌ ' + dqCount + ' disqualified\n\n';
        out += '---\n\n';

        // ---- Per-study cards, ranked ----
        Integer rank = 1;
        for (StudyVerdict v : ranked) {
            out += '### ' + rank + '. ' + v.statusIcon + ' ' + v.studyName + '\n';
            out += '**' + v.matchScore + '% match** ' + scoreBar(v.matchScore)
                + '  ·  _' + v.status + '_\n\n';
            out += 'Scorecard: ✅ ' + v.passes.size() + ' passed  ·  ⚠️ '
                + v.warnings.size() + ' to verify  ·  ❌ ' + v.disqualifiers.size() + ' blockers\n';
            for (String d : v.disqualifiers) out += '- ❌ ' + d + '\n';
            for (String w : v.warnings) out += '- ⚠️ ' + w + '\n';
            for (String p : v.passes) out += '- ✅ ' + p + '\n';
            out += '\n';
            rank++;
        }

        out += '---\n\n';
        out += '📌 **Data gaps — recruiter must confirm verbally:**\n';
        for (String g : DATA_GAPS) out += '- ' + g + '\n';
        return out;
    }

    // Renders a 10-segment visual bar, e.g. 70 → ▓▓▓▓▓▓▓░░░
    @TestVisible
    private static String scoreBar(Integer score) {
        Integer pct = (score == null) ? 0 : score;
        Integer filled = (Integer)((pct / 10.0).round());
        if (filled < 0) filled = 0;
        if (filled > 10) filled = 10;
        String bar = '';
        for (Integer i = 0; i < 10; i++) bar += (i < filled) ? '▓' : '░';
        return bar;
    }

    // Rank: highest match score first; ties broken by fewer disqualifiers.
    private class VerdictRankComparator implements System.Comparator<StudyVerdict> {
        public Integer compare(StudyVerdict a, StudyVerdict b) {
            Integer sa = (a.matchScore == null) ? 0 : a.matchScore;
            Integer sb = (b.matchScore == null) ? 0 : b.matchScore;
            if (sa != sb) return sb - sa; // descending
            return a.disqualifiers.size() - b.disqualifiers.size();
        }
    }

    // ============================================================================
    // SUPPORT TYPES
    // ============================================================================

    public class StudyVerdict {
        @AuraEnabled public String studyCode;
        @AuraEnabled public String studyName;
        @AuraEnabled public String status;       // Likely Eligible / Needs Recruiter Verification / Disqualified
        @AuraEnabled public String statusIcon;
        @AuraEnabled public Integer matchScore;  // 0–100 confidence for at-a-glance ranking
        @AuraEnabled public List<String> passes;
        @AuraEnabled public List<String> warnings;
        @AuraEnabled public List<String> disqualifiers;
    }

    public class ScreeningException extends Exception {}

    private class StudyNameComparator implements System.Comparator<Study__mdt> {
        public Integer compare(Study__mdt a, Study__mdt b) {
            String an = a.Study_Name__c == null ? '' : a.Study_Name__c;
            String bn = b.Study_Name__c == null ? '' : b.Study_Name__c;
            return an.compareTo(bn);
        }
    }

    private static String blankSafe(String s) { return s == null ? '' : s; }

    private static Boolean textMatches(String haystack, String needle, String matchType) {
        if (String.isBlank(haystack) || String.isBlank(needle)) return false;
        if (matchType == 'Equals') return haystack.equalsIgnoreCase(needle);
        if (matchType == 'Contains') return haystack.contains(needle);
        if (matchType == 'StartsWith') return haystack.startsWith(needle);
        return false;
    }
}
