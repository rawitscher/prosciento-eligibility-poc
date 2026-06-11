@IsTest
private class EligibilityScreeningControllerTest {

    @IsTest
    static void screenPatient_blankId_returnsFailure() {
        Test.startTest();
        EligibilityScreeningController.ScreeningResult r =
            EligibilityScreeningController.screenPatient(null);
        Test.stopTest();
        System.assertEquals(false, r.isSuccess, 'blank id should not succeed');
        System.assertNotEquals(null, r.errorMessage);
    }

    @IsTest
    static void screenPatient_returnsStructuredResult() {
        // Create a Person Account if possible
        List<RecordType> rts = [SELECT Id FROM RecordType WHERE SobjectType='Account' AND IsPersonType=true AND IsActive=true LIMIT 1];
        Account a;
        if (!rts.isEmpty()) {
            a = new Account(FirstName='Test', LastName='Patient', RecordTypeId=rts[0].Id);
        } else {
            a = new Account(Name='Test Patient');
        }
        insert a;

        Test.startTest();
        EligibilityScreeningController.ScreeningResult result =
            EligibilityScreeningController.screenPatient(a.Id);
        Test.stopTest();

        System.assertNotEquals(null, result);
        System.assertEquals(true, result.isSuccess, 'expected success: ' + result.errorMessage);
        System.assertNotEquals(null, result.verdicts, 'verdicts should be deserialized');
    }
}
