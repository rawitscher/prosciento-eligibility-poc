// Verifies the LWC's @AuraEnabled controller path works end-to-end.
List<Account> accts = [SELECT Id, Name FROM Account WHERE FirstName='Alex' AND LastName='Martinez' LIMIT 1];
if (accts.isEmpty()) {
    System.debug('Alex Martinez not found — run seed-alex-martinez.apex first.');
    return;
}
EligibilityScreeningController.ScreeningResult r =
    EligibilityScreeningController.screenPatient(accts[0].Id);

System.debug('isSuccess=' + r.isSuccess);
System.debug('patientName=' + r.patientName);
System.debug('verdicts count=' + (r.verdicts == null ? 0 : r.verdicts.size()));
if (r.verdicts != null) {
    for (StudyEligibilityScreener.StudyVerdict v : r.verdicts) {
        System.debug('--- ' + v.studyName + ' -> ' + v.status);
        for (String p : v.passes)        System.debug('  PASS: ' + p);
        for (String w : v.warnings)      System.debug('  WARN: ' + w);
        for (String d : v.disqualifiers) System.debug('  DISQ: ' + d);
    }
}
