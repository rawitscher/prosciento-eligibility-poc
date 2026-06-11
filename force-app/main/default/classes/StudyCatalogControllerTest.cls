@IsTest
private class StudyCatalogControllerTest {
    @IsTest
    static void getActiveStudies_returnsList() {
        Test.startTest();
        List<StudyCatalogController.StudyDTO> studies = StudyCatalogController.getActiveStudies();
        Test.stopTest();
        System.assertNotEquals(null, studies);
        // Deployed studies should appear here; we just confirm the call succeeds.
        for (StudyCatalogController.StudyDTO s : studies) {
            System.assertNotEquals(null, s.studyName);
        }
    }
}
