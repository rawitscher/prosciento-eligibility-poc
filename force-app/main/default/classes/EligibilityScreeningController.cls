/**
 * Aura-enabled controller for the eligibilityScreening LWC.
 * Thin wrapper around StudyEligibilityScreener that returns a deserialized
 * payload (so the LWC doesn't have to JSON.parse).
 */
public with sharing class EligibilityScreeningController {

    public class ScreeningResult {
        @AuraEnabled public Boolean isSuccess;
        @AuraEnabled public String errorMessage;
        @AuraEnabled public String patientName;
        @AuraEnabled public String summaryMarkdown;
        @AuraEnabled public List<StudyEligibilityScreener.StudyVerdict> verdicts;
    }

    /**
     * Screens a single patient (Person Account) for eligibility against all active studies.
     * @param patientId Person Account Id of the patient to screen.
     * @return A ScreeningResult with structured per-study verdicts for the LWC to render.
     */
    @AuraEnabled(cacheable=false)
    public static ScreeningResult screenPatient(String patientId) {
        ScreeningResult out = new ScreeningResult();
        try {
            StudyEligibilityScreener.ScreenRequest req = new StudyEligibilityScreener.ScreenRequest();
            req.patientId = patientId;
            List<StudyEligibilityScreener.ScreenResponse> resps =
                StudyEligibilityScreener.screen(new List<StudyEligibilityScreener.ScreenRequest>{ req });

            StudyEligibilityScreener.ScreenResponse r = resps[0];
            out.isSuccess = r.isSuccess;
            out.errorMessage = r.errorMessage;
            out.patientName = r.patientName;
            out.summaryMarkdown = r.summaryMarkdown;
            if (r.verdictsJson != null) {
                out.verdicts = (List<StudyEligibilityScreener.StudyVerdict>) JSON.deserialize(
                    r.verdictsJson,
                    List<StudyEligibilityScreener.StudyVerdict>.class
                );
            }
            return out;
        } catch (Exception e) {
            out.isSuccess = false;
            out.errorMessage = e.getMessage();
            throw new AuraHandledException('Eligibility screening failed: ' + e.getMessage());
        }
    }
}
