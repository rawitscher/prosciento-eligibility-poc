// Seeds the demo patient "Alex Martinez" with all related Health Cloud records
// matching the ProSciento eligibility POC spec.
// Run with:  sf apex run --file scripts/apex/seed-alex-martinez.apex --target-org YOUR_ORG_ALIAS

// ----- Resolve Person Account record type -----
List<RecordType> rts = [
    SELECT Id FROM RecordType
    WHERE SobjectType = 'Account' AND IsPersonType = true AND IsActive = true
    LIMIT 1
];
if (rts.isEmpty()) {
    throw new System.NoAccessException();
}
Id personRtId = rts[0].Id;

// ----- Upsert (find or create) Alex Martinez -----
List<Account> existing = [
    SELECT Id FROM Account WHERE FirstName = 'Alex' AND LastName = 'Martinez' AND IsPersonAccount = true
    LIMIT 1
];
Account alex;
if (!existing.isEmpty()) {
    alex = existing[0];
    System.debug('Existing Alex Martinez found: ' + alex.Id + '. Will refresh related records.');
    // Clean up old child records so we don't double-insert
    delete [SELECT Id FROM CareObservation WHERE ObservedSubjectId = :alex.Id];
    delete [SELECT Id FROM DiagnosticSummary WHERE PatientId = :alex.Id];
    delete [SELECT Id FROM MedicationRequest WHERE PatientId = :alex.Id];
    delete [SELECT Id FROM HealthCondition WHERE PatientId = :alex.Id];
    delete [SELECT Id FROM PatientMedicalProcedure WHERE PatientId = :alex.Id];
    delete [SELECT Id FROM AllergyIntolerance WHERE PatientId = :alex.Id];
    delete [SELECT Id FROM CareProgramEnrollee WHERE AccountId = :alex.Id];
} else {
    alex = new Account(
        FirstName = 'Alex',
        LastName = 'Martinez',
        RecordTypeId = personRtId,
        PersonBirthdate = Date.today().addYears(-45)
    );
    insert alex;
    System.debug('Created Alex Martinez: ' + alex.Id);
}

// Set person fields via update so person fields go through Account.*__pc
alex.AgeCalc__pc = 45;
alex.Sex__pc = 'Male';
alex.Ilicit_Drug_Use__pc = 'No';
// Gender__pc — the org already has namespaced versions; safest to skip the unmanaged one if not deployed
update alex;

// ----- CareObservation: BMI = 31.2 -----
CareObservation bmi = new CareObservation(
    Name = 'BMI',
    NumericValue = 31.2,
    Active__c = true,
    ObservedSubjectId = alex.Id,
    ObservationStatus = 'Final',
    EffectiveDateTime = Datetime.now().addDays(-7)
);
insert bmi;

// ----- DiagnosticSummary: HbA1c = 7.8% on 2026-03-15 -----
// Note: standard DiagnosticSummary.Status picklist is restricted to Active/Completed/etc.
// We use a custom Test_Type__c text field to identify HbA1c records.
DiagnosticSummary hba1c = new DiagnosticSummary(
    Status = 'Completed',
    Test_Type__c = 'HbA1c',
    Value__c = 7.8,
    TestDate__c = Date.newInstance(2026, 3, 15),
    PatientId = alex.Id
);
insert hba1c;

// ----- Medication records (required parent for MedicationRequest in this org) -----
List<Medication> existingMeds = [SELECT Id, Name FROM Medication WHERE Name IN ('Metformin (Demo)', 'Atorvastatin (Demo)')];
Map<String, Id> medByName = new Map<String, Id>();
for (Medication m : existingMeds) medByName.put(m.Name, m.Id);

if (!medByName.containsKey('Metformin (Demo)')) {
    Medication m = new Medication(Name = 'Metformin (Demo)', Status = 'Active');
    insert m;
    medByName.put(m.Name, m.Id);
}
if (!medByName.containsKey('Atorvastatin (Demo)')) {
    Medication m = new Medication(Name = 'Atorvastatin (Demo)', Status = 'Active');
    insert m;
    medByName.put(m.Name, m.Id);
}

// ----- MedicationRequest: Metformin (2024-11-01) and Atorvastatin (2025-08-01) -----
MedicationRequest met = new MedicationRequest(
    Medication_Generic_Name__c = 'Metformin',
    Medication_Class__c = 'Biguanide',
    Status = 'Active',
    Type = 'Order',
    StartDate__c = Date.newInstance(2024, 11, 1),
    PatientId = alex.Id,
    MedicationId = medByName.get('Metformin (Demo)')
);
MedicationRequest ator = new MedicationRequest(
    Medication_Generic_Name__c = 'Atorvastatin',
    Medication_Name__c = 'Lipitor',
    Medication_Class__c = 'Statin (OATP1B1/OATP1B3 substrate)',
    Status = 'Active',
    Type = 'Order',
    StartDate__c = Date.newInstance(2025, 8, 1),
    PatientId = alex.Id,
    MedicationId = medByName.get('Atorvastatin (Demo)')
);
insert new List<MedicationRequest>{ met, ator };

// ----- HealthCondition: Type 2 Diabetes -----
HealthCondition t2d = new HealthCondition(
    Condition_Name__c = 'Type 2 Diabetes',
    ConditionStatus = 'Active',
    OnsetStartDateTime__c = Datetime.newInstance(2022, 1, 1, 0, 0, 0),
    PatientId = alex.Id
);
insert t2d;

// ----- CampaignMember (Distance from Site = 8 miles) -----
// Requires a Campaign to link to. Create one if missing.
List<Campaign> camps = [SELECT Id FROM Campaign WHERE Name = 'Terns MAD T3 Recruitment' LIMIT 1];
Campaign camp;
if (camps.isEmpty()) {
    camp = new Campaign(Name = 'Terns MAD T3 Recruitment', IsActive = true);
    insert camp;
} else {
    camp = camps[0];
}
// CampaignMember needs ContactId (the PersonContact)
Account refreshed = [SELECT Id, PersonContactId FROM Account WHERE Id = :alex.Id LIMIT 1];
if (refreshed.PersonContactId != null) {
    // Remove any prior member, then add fresh
    delete [SELECT Id FROM CampaignMember WHERE CampaignId = :camp.Id AND ContactId = :refreshed.PersonContactId];
    CampaignMember cm = new CampaignMember(
        CampaignId = camp.Id,
        ContactId = refreshed.PersonContactId,
        Study_Name__c = 'Terns MAD T3',
        Distance_from_Site_Miles__c = 8
    );
    insert cm;
}

System.debug('=== Alex Martinez seeded. Account Id: ' + alex.Id + ' ===');
System.debug('=== Use this Id in the Eligibility Screening Agent ===');
