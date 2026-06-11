/**
 * @AuraEnabled controller exposing the active Study__mdt catalog (with
 * exclusion-rule counts) to the studyCatalog LWC.
 */
public with sharing class StudyCatalogController {

    public class StudyDTO {
        @AuraEnabled public String studyCode;
        @AuraEnabled public String studyName;
        @AuraEnabled public Decimal minAge;
        @AuraEnabled public Decimal maxAge;
        @AuraEnabled public Decimal minBMI;
        @AuraEnabled public Decimal maxBMI;
        @AuraEnabled public Decimal minHbA1c;
        @AuraEnabled public Decimal maxHbA1c;
        @AuraEnabled public Boolean requiresHbA1c;
        @AuraEnabled public Decimal maxDistanceMiles;
        @AuraEnabled public String notes;
        @AuraEnabled public Integer exclusionRuleCount;
    }

    @AuraEnabled(cacheable=true)
    public static List<StudyDTO> getActiveStudies() {
        // Count exclusion rules per study
        Map<String, Integer> ruleCountByStudy = new Map<String, Integer>();
        for (Study_Exclusion_Rule__mdt r : [
            SELECT Study__r.DeveloperName FROM Study_Exclusion_Rule__mdt
        ]) {
            String key = (r.Study__r != null) ? r.Study__r.DeveloperName : null;
            if (key == null) continue;
            ruleCountByStudy.put(key, (ruleCountByStudy.containsKey(key) ? ruleCountByStudy.get(key) : 0) + 1);
        }

        List<StudyDTO> result = new List<StudyDTO>();
        for (Study__mdt s : Study__mdt.getAll().values()) {
            if (s.Active__c != true) continue;
            StudyDTO d = new StudyDTO();
            d.studyCode = s.Study_Code__c;
            d.studyName = s.Study_Name__c;
            d.minAge = s.Min_Age__c;
            d.maxAge = s.Max_Age__c;
            d.minBMI = s.Min_BMI__c;
            d.maxBMI = s.Max_BMI__c;
            d.minHbA1c = s.Min_HbA1c__c;
            d.maxHbA1c = s.Max_HbA1c__c;
            d.requiresHbA1c = s.Requires_HbA1c__c;
            d.maxDistanceMiles = s.Max_Distance_Miles__c;
            d.notes = s.Notes__c;
            d.exclusionRuleCount = ruleCountByStudy.containsKey(s.DeveloperName)
                ? ruleCountByStudy.get(s.DeveloperName) : 0;
            result.add(d);
        }
        result.sort(new StudyNameComparator());
        return result;
    }

    private class StudyNameComparator implements System.Comparator<StudyDTO> {
        public Integer compare(StudyDTO a, StudyDTO b) {
            String an = a.studyName == null ? '' : a.studyName;
            String bn = b.studyName == null ? '' : b.studyName;
            return an.compareTo(bn);
        }
    }
}
