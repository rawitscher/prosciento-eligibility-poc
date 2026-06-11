#!/usr/bin/env python3
"""Generate Salesforce custom field XML metadata for the ProSciento eligibility POC."""
import os, pathlib

BASE = pathlib.Path(__file__).parent.parent / "force-app/main/default/objects"

# (object, field_dev_name, label, type, extras_dict)
FIELDS = [
    # Contact (person account fields surfaced as Account.*__pc)
    ("Contact", "AgeCalc", "Age (Calculated)", "Number", {"precision": "3", "scale": "0"}),
    ("Contact", "Fertility_Status", "Fertility Status", "Picklist", {"values": ["Pre-menopausal", "Post-menopausal", "Sterile", "Unknown"]}),
    ("Contact", "Contraceptive_Method", "Contraceptive Method", "Picklist", {"values": ["None", "Hormonal", "IUD", "Barrier", "Sterilization", "Abstinence", "Unknown"]}),
    ("Contact", "Sex", "Sex (Biological)", "Picklist", {"values": ["Male", "Female", "Intersex", "Unknown"]}),
    ("Contact", "Ilicit_Drug_Use", "Illicit Drug Use", "Picklist", {"values": ["Yes", "No", "Unknown"]}),
    ("Contact", "Ilicit_Drug_Use_Options", "Illicit Drug Use Options", "MultiselectPicklist", {"values": ["THC", "Cocaine", "Methamphetamine", "Opioids", "Other"]}),
    # CareObservation
    ("CareObservation", "Active", "Active", "Checkbox", {"defaultValue": "false"}),
    # DiagnosticSummary
    ("DiagnosticSummary", "Value", "Numeric Value", "Number", {"precision": "8", "scale": "2"}),
    ("DiagnosticSummary", "TestDate", "Test Date", "Date", {}),
    # MedicationRequest
    ("MedicationRequest", "Medication_Generic_Name", "Medication Generic Name", "Text", {"length": "255"}),
    ("MedicationRequest", "Medication_Name", "Medication Brand Name", "Text", {"length": "255"}),
    ("MedicationRequest", "Medication_Class", "Medication Class", "Text", {"length": "255"}),
    ("MedicationRequest", "StartDate", "Start Date", "Date", {}),
    # HealthCondition
    ("HealthCondition", "Condition_Name", "Condition Name", "Text", {"length": "255"}),
    ("HealthCondition", "OnsetStartDateTime", "Onset Start (Custom)", "DateTime", {}),
    # PatientMedicalProcedure
    ("PatientMedicalProcedure", "Medical_Procedure_Name", "Medical Procedure Name", "Text", {"length": "255"}),
    # AllergyIntolerance
    ("AllergyIntolerance", "Allergy_Name", "Allergy Name", "Text", {"length": "255"}),
    # CareProgram
    ("CareProgram", "Parent_Study", "Parent Study", "Lookup", {"referenceTo": "CareProgram", "relationshipLabel": "Sub Programs", "relationshipName": "Sub_Programs"}),
    ("CareProgram", "Study_Type", "Study Type", "Picklist", {"values": ["Phase 1", "Phase 2", "Phase 3", "Observational", "Screening"]}),
    # CampaignMember
    ("CampaignMember", "Study_Name", "Study Name", "Text", {"length": "255"}),
    ("CampaignMember", "Distance_from_Site_Miles", "Distance from Site (miles)", "Number", {"precision": "6", "scale": "1"}),
]

def write_field(obj, dev_name, label, ftype, extras):
    path = BASE / obj / "fields" / f"{dev_name}__c.field-meta.xml"
    path.parent.mkdir(parents=True, exist_ok=True)
    parts = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<CustomField xmlns="http://soap.sforce.com/2006/04/metadata">',
        f'    <fullName>{dev_name}__c</fullName>',
        f'    <label>{label}</label>',
        f'    <type>{ftype}</type>',
    ]
    if ftype == "Number":
        parts.append(f'    <precision>{extras["precision"]}</precision>')
        parts.append(f'    <scale>{extras["scale"]}</scale>')
    elif ftype == "Text":
        parts.append(f'    <length>{extras["length"]}</length>')
    elif ftype == "Checkbox":
        parts.append(f'    <defaultValue>{extras["defaultValue"]}</defaultValue>')
    elif ftype == "Lookup":
        parts.append(f'    <referenceTo>{extras["referenceTo"]}</referenceTo>')
        parts.append(f'    <relationshipLabel>{extras["relationshipLabel"]}</relationshipLabel>')
        parts.append(f'    <relationshipName>{extras["relationshipName"]}</relationshipName>')
        parts.append('    <deleteConstraint>SetNull</deleteConstraint>')
    elif ftype in ("Picklist", "MultiselectPicklist"):
        parts.append('    <valueSet>')
        parts.append('        <restricted>true</restricted>')
        parts.append('        <valueSetDefinition>')
        parts.append('            <sorted>false</sorted>')
        for v in extras["values"]:
            parts.append('            <value>')
            parts.append(f'                <fullName>{v}</fullName>')
            parts.append(f'                <label>{v}</label>')
            parts.append('                <default>false</default>')
            parts.append('            </value>')
        parts.append('        </valueSetDefinition>')
        parts.append('    </valueSet>')
        if ftype == "MultiselectPicklist":
            parts.append('    <visibleLines>4</visibleLines>')
    parts.append('</CustomField>')
    path.write_text("\n".join(parts) + "\n")
    print(f"Wrote {path}")

if __name__ == "__main__":
    for f in FIELDS:
        write_field(*f)
    print(f"\nTotal: {len(FIELDS)} fields")
