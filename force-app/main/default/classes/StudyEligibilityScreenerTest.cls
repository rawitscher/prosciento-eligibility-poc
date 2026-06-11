@IsTest
private class StudyEligibilityScreenerTest {

    @IsTest
    static void screen_blankPatientId_returnsError() {
        StudyEligibilityScreener.ScreenRequest req = new StudyEligibilityScreener.ScreenRequest();
        req.patientId = null;

        Test.startTest();
        List<StudyEligibilityScreener.ScreenResponse> resp =
            StudyEligibilityScreener.screen(new List<StudyEligibilityScreener.ScreenRequest>{ req });
        Test.stopTest();

        System.assertEquals(1, resp.size());
        System.assertEquals(false, resp[0].isSuccess, 'should fail on blank id');
        System.assert(resp[0].errorMessage != null, 'should populate errorMessage');
    }

    @IsTest
    static void screen_nonexistentPatient_returnsError() {
        StudyEligibilityScreener.ScreenRequest req = new StudyEligibilityScreener.ScreenRequest();
        // Build a fake but well-formed Account Id
        req.patientId = '001000000000000AAA';

        Test.startTest();
        List<StudyEligibilityScreener.ScreenResponse> resp =
            StudyEligibilityScreener.screen(new List<StudyEligibilityScreener.ScreenRequest>{ req });
        Test.stopTest();

        System.assertEquals(false, resp[0].isSuccess);
    }

    @IsTest
    static void screen_personAccount_returnsSummary() {
        // Create a Person Account. The org has Person Accounts enabled (HLS Industry Demo Org).
        Account person = createPersonAccount('Test Patient');

        // Add minimal Health Cloud records so loadPatientSnapshot has something to chew on.
        insert new CareObservation(
            Name = 'BMI',
            NumericValue = 30.0,
            Active__c = true,
            ObservedSubjectId = person.Id,
            ObservationStatus = 'Final'
        );
        insert new DiagnosticSummary(
            Status = 'Completed',
            Test_Type__c = 'HbA1c',
            Value__c = 7.5,
            TestDate__c = Date.today().addDays(-30),
            PatientId = person.Id
        );

        StudyEligibilityScreener.ScreenRequest req = new StudyEligibilityScreener.ScreenRequest();
        req.patientId = person.Id;

        Test.startTest();
        List<StudyEligibilityScreener.ScreenResponse> resp =
            StudyEligibilityScreener.screen(new List<StudyEligibilityScreener.ScreenRequest>{ req });
        Test.stopTest();

        System.assertEquals(1, resp.size());
        System.assertEquals(true, resp[0].isSuccess, 'expected success: ' + resp[0].errorMessage);
        System.assert(resp[0].summaryMarkdown != null, 'summary should be present');
        System.assert(resp[0].summaryMarkdown.contains('Test Patient'), 'summary should mention patient');
        System.assert(resp[0].verdictsJson != null, 'verdicts JSON should be present');
    }

    @IsTest
    static void evaluateRule_disqualifyOnMedicationGenericWithinLookback() {
        StudyEligibilityScreener.PatientSnapshot snap = new StudyEligibilityScreener.PatientSnapshot();
        snap.activeMedications = new List<MedicationRequest>{
            new MedicationRequest(
                Medication_Generic_Name__c = 'Atorvastatin',
                Medication_Class__c = 'Statin',
                StartDate__c = Date.today().addDays(-30),
                Status = 'Active'
            )
        };

        Study_Exclusion_Rule__mdt rule = new Study_Exclusion_Rule__mdt(
            Category__c = 'Medication Generic',
            Match_Value__c = 'Atorvastatin',
            Match_Type__c = 'Equals',
            Lookback_Days__c = 90,
            Stability_Days__c = 0,
            Action__c = 'Disqualify',
            Reason__c = 'Statin within 3 months'
        );

        StudyEligibilityScreener.StudyVerdict v = new StudyEligibilityScreener.StudyVerdict();
        v.passes = new List<String>();
        v.warnings = new List<String>();
        v.disqualifiers = new List<String>();

        StudyEligibilityScreener.evaluateRule(rule, snap, v);
        System.assertEquals(1, v.disqualifiers.size(), 'should disqualify on Atorvastatin within 90d lookback');
    }

    @IsTest
    static void evaluateRule_disqualifyOnMissingStabilityWindow() {
        StudyEligibilityScreener.PatientSnapshot snap = new StudyEligibilityScreener.PatientSnapshot();
        snap.activeMedications = new List<MedicationRequest>{
            new MedicationRequest(
                Medication_Generic_Name__c = 'Metformin',
                Medication_Class__c = 'Biguanide',
                StartDate__c = Date.today().addDays(-30),
                Status = 'Active'
            )
        };

        Study_Exclusion_Rule__mdt rule = new Study_Exclusion_Rule__mdt(
            Category__c = 'Medication Generic',
            Match_Value__c = 'Metformin',
            Match_Type__c = 'Equals',
            Lookback_Days__c = 0,
            Stability_Days__c = 180, // requires 6 months stable
            Action__c = 'Disqualify',
            Reason__c = 'Metformin not discontinued >= 6 months'
        );

        StudyEligibilityScreener.StudyVerdict v = new StudyEligibilityScreener.StudyVerdict();
        v.passes = new List<String>();
        v.warnings = new List<String>();
        v.disqualifiers = new List<String>();

        StudyEligibilityScreener.evaluateRule(rule, snap, v);
        System.assertEquals(1, v.disqualifiers.size(),
            'Metformin started 30 days ago does not meet 180-day stability requirement → disqualify');
    }

    @IsTest
    static void evaluateRule_otherCategoryAlwaysWarns() {
        StudyEligibilityScreener.PatientSnapshot snap = new StudyEligibilityScreener.PatientSnapshot();
        Study_Exclusion_Rule__mdt rule = new Study_Exclusion_Rule__mdt(
            Category__c = 'Other',
            Match_Value__c = 'Anything',
            Match_Type__c = 'Equals',
            Action__c = 'Needs Verification',
            Reason__c = 'Ask recruiter about supplements'
        );
        StudyEligibilityScreener.StudyVerdict v = new StudyEligibilityScreener.StudyVerdict();
        v.passes = new List<String>();
        v.warnings = new List<String>();
        v.disqualifiers = new List<String>();

        StudyEligibilityScreener.evaluateRule(rule, snap, v);
        System.assertEquals(1, v.warnings.size());
    }

    // ----- helpers -----

    private static Account createPersonAccount(String name) {
        // Find a Person Account record type
        List<RecordType> rts = [
            SELECT Id FROM RecordType
            WHERE SobjectType = 'Account' AND IsPersonType = true AND IsActive = true
            LIMIT 1
        ];
        if (rts.isEmpty()) {
            // No person account record type — skip (org may not have Person Accounts enabled)
            // Return a regular account so other tests still pass
            Account a = new Account(Name = name);
            insert a;
            return a;
        }
        Account a = new Account(
            FirstName = name.split(' ')[0],
            LastName = name.split(' ').size() > 1 ? name.split(' ')[1] : 'Patient',
            RecordTypeId = rts[0].Id
        );
        insert a;
        return a;
    }
}
