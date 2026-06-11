#!/usr/bin/env python3
"""Generate Custom Metadata Type field XML."""
import pathlib

BASE = pathlib.Path(__file__).parent.parent / "force-app/main/default/objects"

CMT_FIELDS = [
    # Study__mdt
    ("Study__mdt", "Study_Code", "Study Code", "Text", {"length": "40"}),
    ("Study__mdt", "Study_Name", "Study Name", "Text", {"length": "120"}),
    ("Study__mdt", "Active", "Active", "Checkbox", {"defaultValue": "true"}),
    ("Study__mdt", "Min_Age", "Min Age", "Number", {"precision": "3", "scale": "0"}),
    ("Study__mdt", "Max_Age", "Max Age", "Number", {"precision": "3", "scale": "0"}),
    ("Study__mdt", "Min_BMI", "Min BMI", "Number", {"precision": "5", "scale": "1"}),
    ("Study__mdt", "Max_BMI", "Max BMI", "Number", {"precision": "5", "scale": "1"}),
    ("Study__mdt", "Min_HbA1c", "Min HbA1c", "Number", {"precision": "4", "scale": "1"}),
    ("Study__mdt", "Max_HbA1c", "Max HbA1c", "Number", {"precision": "4", "scale": "1"}),
    ("Study__mdt", "Requires_HbA1c", "Requires HbA1c", "Checkbox", {"defaultValue": "false"}),
    ("Study__mdt", "Max_Distance_Miles", "Max Distance (miles)", "Number", {"precision": "5", "scale": "0"}),
    ("Study__mdt", "Excludes_Smoking", "Excludes Smoking", "Checkbox", {"defaultValue": "false"}),
    ("Study__mdt", "Excludes_THC", "Excludes THC/Cannabis", "Checkbox", {"defaultValue": "false"}),
    ("Study__mdt", "Excludes_Major_Surgery_Months", "Excludes Major Surgery (months)", "Number", {"precision": "3", "scale": "0"}),
    ("Study__mdt", "Notes", "Notes", "LongTextArea", {"length": "32768", "visibleLines": "5"}),
    # Study_Exclusion_Rule__mdt
    ("Study_Exclusion_Rule__mdt", "Study", "Study", "MetadataRelationship", {"referenceTo": "Study__mdt", "relationshipLabel": "Exclusion Rules", "relationshipName": "Exclusion_Rules"}),
    ("Study_Exclusion_Rule__mdt", "Category", "Category", "Picklist", {"values": ["Medication Class", "Medication Generic", "Condition", "Procedure", "Allergy", "Prior Study", "Other"]}),
    ("Study_Exclusion_Rule__mdt", "Match_Value", "Match Value", "Text", {"length": "255"}),
    ("Study_Exclusion_Rule__mdt", "Match_Type", "Match Type", "Picklist", {"values": ["Equals", "Contains", "StartsWith"]}),
    ("Study_Exclusion_Rule__mdt", "Lookback_Days", "Lookback Days (0 = ever)", "Number", {"precision": "5", "scale": "0"}),
    ("Study_Exclusion_Rule__mdt", "Stability_Days", "Required Stability Days", "Number", {"precision": "5", "scale": "0"}),
    ("Study_Exclusion_Rule__mdt", "Action", "Action", "Picklist", {"values": ["Disqualify", "Needs Verification", "Allow"]}),
    ("Study_Exclusion_Rule__mdt", "Reason", "Reason / Verification Prompt", "Text", {"length": "255"}),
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
    elif ftype == "LongTextArea":
        parts.append(f'    <length>{extras["length"]}</length>')
        parts.append(f'    <visibleLines>{extras["visibleLines"]}</visibleLines>')
    elif ftype == "Checkbox":
        parts.append(f'    <defaultValue>{extras["defaultValue"]}</defaultValue>')
    elif ftype == "MetadataRelationship":
        parts.append(f'    <referenceTo>{extras["referenceTo"]}</referenceTo>')
        parts.append(f'    <relationshipLabel>{extras["relationshipLabel"]}</relationshipLabel>')
        if "relationshipName" in extras:
            parts.append(f'    <relationshipName>{extras["relationshipName"]}</relationshipName>')
    elif ftype in ("Picklist",):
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
    parts.append('</CustomField>')
    path.write_text("\n".join(parts) + "\n")

if __name__ == "__main__":
    for f in CMT_FIELDS:
        write_field(*f)
    print(f"Wrote {len(CMT_FIELDS)} CMT fields")
