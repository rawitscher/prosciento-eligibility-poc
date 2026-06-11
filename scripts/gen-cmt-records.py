#!/usr/bin/env python3
"""Generate Custom Metadata records for studies and exclusion rules."""
import pathlib

BASE = pathlib.Path(__file__).parent.parent / "force-app/main/default/customMetadata"
BASE.mkdir(parents=True, exist_ok=True)

STUDIES = [
    {
        "dev": "Terns_MAD_T3",
        "label": "Terns MAD T3",
        "code": "TERNS-MAD-T3",
        "name": "Terns MAD T3",
        "active": True,
        "min_age": 18, "max_age": 70,
        "min_bmi": 25, "max_bmi": 42,
        "min_hba1c": 6.5, "max_hba1c": 10.5, "requires_hba1c": True,
        "max_dist": 50,
        "excludes_smoking": True, "excludes_thc": True,
        "excludes_major_surgery_months": 6,
        "notes": "T2D study. Allows Metformin. Excludes other oral antidiabetics not discontinued >=6mo. Excludes GLP-1 within 6mo. Statins require PI verification on some arms.",
    },
    {
        "dev": "MBX_MAD_Part_B",
        "label": "MBX MAD Part B (Cohort B2-R)",
        "code": "MBX-MAD-PartB",
        "name": "MBX MAD Part B",
        "active": True,
        "min_age": 18, "max_age": 65,
        "min_bmi": 25, "max_bmi": 40,
        "min_hba1c": 6.5, "max_hba1c": 11.0, "requires_hba1c": True,
        "max_dist": 50,
        "excludes_smoking": True, "excludes_thc": True,
        "excludes_major_surgery_months": 6,
        "notes": "T2D study. Strict OATP1B1/OATP1B3 substrate exclusions: statins, ACE-I, ARBs all within 3mo. Antidiabetics including Metformin must be discontinued >=6mo. GLP-1 within 6mo excluded.",
    },
    {
        "dev": "Regeneron_RG1033_Part_B",
        "label": "Regeneron RG1033 Part B",
        "code": "REGN-RG1033-PartB",
        "name": "Regeneron RG1033 Part B",
        "active": True,
        "min_age": 18, "max_age": 75,
        "min_bmi": 22, "max_bmi": 38,
        "min_hba1c": None, "max_hba1c": None, "requires_hba1c": False,
        "max_dist": 50,
        "excludes_smoking": False, "excludes_thc": True,
        "excludes_major_surgery_months": 6,
        "notes": "Metabolic/muscle study. Allows Metformin and statins (if stable >=3mo, no myalgia). Excludes anticoagulants, antiplatelets, anti-obesity drugs, anabolic steroids, growth hormone, high-dose antioxidants.",
    },
]

# (study_dev, dev_suffix, category, value, match, lookback, stability, action, reason)
EXCLUSION_RULES = [
    # ===== Terns MAD T3 =====
    ("Terns_MAD_T3", "GLP1_Dulaglutide", "Medication Generic", "Dulaglutide", "Equals", 180, 0, "Disqualify", "GLP-1 receptor agonist used within 6 months"),
    ("Terns_MAD_T3", "GLP1_Semaglutide", "Medication Generic", "Semaglutide", "Equals", 180, 0, "Disqualify", "GLP-1 receptor agonist used within 6 months"),
    ("Terns_MAD_T3", "GLP1_Liraglutide", "Medication Generic", "Liraglutide", "Equals", 180, 0, "Disqualify", "GLP-1 receptor agonist used within 6 months"),
    ("Terns_MAD_T3", "GLP1_Exenatide", "Medication Generic", "Exenatide", "Equals", 180, 0, "Disqualify", "GLP-1 receptor agonist used within 6 months"),
    ("Terns_MAD_T3", "Statin_Class", "Medication Class", "Statin", "Contains", 0, 0, "Needs Verification", "Statin use: confirm with PI whether this arm restricts statins"),
    ("Terns_MAD_T3", "Smoking", "Condition", "Smoking", "Contains", 0, 0, "Disqualify", "Active smoking excluded"),
    # ===== MBX MAD Part B =====
    ("MBX_MAD_Part_B", "Statin_Class", "Medication Class", "Statin", "Contains", 90, 0, "Disqualify", "Statin (OATP1B1/OATP1B3 substrate) within 3-month exclusion window"),
    ("MBX_MAD_Part_B", "ACE_Lisinopril", "Medication Generic", "Lisinopril", "Equals", 90, 0, "Disqualify", "ACE inhibitor (OATP substrate) within 3 months"),
    ("MBX_MAD_Part_B", "ACE_Benazepril", "Medication Generic", "Benazepril", "Equals", 90, 0, "Disqualify", "ACE inhibitor (OATP substrate) within 3 months"),
    ("MBX_MAD_Part_B", "ACE_Captopril", "Medication Generic", "Captopril", "Equals", 90, 0, "Disqualify", "ACE inhibitor (OATP substrate) within 3 months"),
    ("MBX_MAD_Part_B", "ACE_Enalapril", "Medication Generic", "Enalapril", "Equals", 90, 0, "Disqualify", "ACE inhibitor (OATP substrate) within 3 months"),
    ("MBX_MAD_Part_B", "ARB_Losartan", "Medication Generic", "Losartan", "Equals", 90, 0, "Disqualify", "ARB within 3 months"),
    ("MBX_MAD_Part_B", "ARB_Valsartan", "Medication Generic", "Valsartan", "Equals", 90, 0, "Disqualify", "ARB within 3 months"),
    ("MBX_MAD_Part_B", "Antidiabetic_Metformin", "Medication Generic", "Metformin", "Equals", 0, 180, "Disqualify", "Metformin not discontinued >=6 months before screening"),
    ("MBX_MAD_Part_B", "GLP1_Class", "Medication Class", "GLP-1", "Contains", 180, 0, "Disqualify", "GLP-1 receptor agonist within 6 months"),
    ("MBX_MAD_Part_B", "Smoking", "Condition", "Smoking", "Contains", 0, 0, "Disqualify", "Active smoking excluded"),
    # ===== Regeneron RG1033 Part B =====
    ("Regeneron_RG1033_Part_B", "Anticoag_Warfarin", "Medication Generic", "Warfarin", "Equals", 0, 0, "Disqualify", "Anticoagulant prohibited"),
    ("Regeneron_RG1033_Part_B", "Anticoag_Heparin", "Medication Generic", "Heparin", "Equals", 0, 0, "Disqualify", "Anticoagulant prohibited"),
    ("Regeneron_RG1033_Part_B", "Antiplatelet_Clopidogrel", "Medication Generic", "Clopidogrel", "Equals", 0, 0, "Disqualify", "Antiplatelet therapy prohibited"),
    ("Regeneron_RG1033_Part_B", "AntiObesity_Phentermine", "Medication Generic", "Phentermine", "Equals", 0, 0, "Disqualify", "Anti-obesity drug prohibited"),
    ("Regeneron_RG1033_Part_B", "AntiObesity_Orlistat", "Medication Generic", "Orlistat", "Equals", 0, 0, "Disqualify", "Anti-obesity drug prohibited"),
    ("Regeneron_RG1033_Part_B", "AntiObesity_Bupropion", "Medication Generic", "Bupropion", "Equals", 0, 0, "Disqualify", "Anti-obesity drug prohibited"),
    ("Regeneron_RG1033_Part_B", "GH_Class", "Medication Class", "Growth Hormone", "Contains", 0, 0, "Disqualify", "Growth hormone prohibited (muscle/mass effect)"),
    ("Regeneron_RG1033_Part_B", "Anabolic_Steroid", "Medication Class", "Anabolic Steroid", "Contains", 0, 0, "Disqualify", "Anabolic steroids prohibited"),
    ("Regeneron_RG1033_Part_B", "Statin_Class", "Medication Class", "Statin", "Contains", 0, 90, "Needs Verification", "Statin allowed if stable >=3 months and no myalgia. Confirm with patient."),
    ("Regeneron_RG1033_Part_B", "Protein_Supplement_Check", "Other", "Protein Supplement", "Contains", 0, 0, "Needs Verification", "Ask patient about new or changing protein supplement regimens"),
    ("Regeneron_RG1033_Part_B", "Myalgia_Check", "Other", "Statin Myalgia", "Contains", 0, 0, "Needs Verification", "If patient on statins, confirm no muscle pain/myalgia"),
]

def study_xml(s):
    rows = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<CustomMetadata xmlns="http://soap.sforce.com/2006/04/metadata" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">',
        f'    <label>{s["label"]}</label>',
        '    <protected>false</protected>',
    ]
    def val(api, vtype, v):
        if v is None or v == "":
            rows.append(f'    <values>')
            rows.append(f'        <field>{api}</field>')
            rows.append(f'        <value xsi:nil="true"/>')
            rows.append(f'    </values>')
        else:
            rows.append(f'    <values>')
            rows.append(f'        <field>{api}</field>')
            rows.append(f'        <value xsi:type="xsd:{vtype}">{v}</value>')
            rows.append(f'    </values>')
    val("Study_Code__c", "string", s["code"])
    val("Study_Name__c", "string", s["name"])
    val("Active__c", "boolean", "true" if s["active"] else "false")
    val("Min_Age__c", "double", s["min_age"])
    val("Max_Age__c", "double", s["max_age"])
    val("Min_BMI__c", "double", s["min_bmi"])
    val("Max_BMI__c", "double", s["max_bmi"])
    val("Min_HbA1c__c", "double", s["min_hba1c"])
    val("Max_HbA1c__c", "double", s["max_hba1c"])
    val("Requires_HbA1c__c", "boolean", "true" if s["requires_hba1c"] else "false")
    val("Max_Distance_Miles__c", "double", s["max_dist"])
    val("Excludes_Smoking__c", "boolean", "true" if s["excludes_smoking"] else "false")
    val("Excludes_THC__c", "boolean", "true" if s["excludes_thc"] else "false")
    val("Excludes_Major_Surgery_Months__c", "double", s["excludes_major_surgery_months"])
    val("Notes__c", "string", s["notes"])
    rows.append('</CustomMetadata>')
    return "\n".join(rows) + "\n"

def rule_xml_with_dev(study_dev, suffix, cat, mv, mt, lb, st, act, reason, dev_short=""):
    label = (study_dev[:10] + ": " + suffix.replace("_"," "))[:40]
    rows = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<CustomMetadata xmlns="http://soap.sforce.com/2006/04/metadata" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xsd="http://www.w3.org/2001/XMLSchema">',
        f'    <label>{label}</label>',
        '    <protected>false</protected>',
    ]
    def val(api, vtype, v):
        rows.append(f'    <values>')
        rows.append(f'        <field>{api}</field>')
        rows.append(f'        <value xsi:type="xsd:{vtype}">{v}</value>')
        rows.append(f'    </values>')
    val("Study__c", "string", study_dev)
    val("Category__c", "string", cat)
    val("Match_Value__c", "string", mv)
    val("Match_Type__c", "string", mt)
    val("Lookback_Days__c", "double", lb)
    val("Stability_Days__c", "double", st)
    val("Action__c", "string", act)
    val("Reason__c", "string", reason)
    rows.append('</CustomMetadata>')
    return "\n".join(rows) + "\n"

for s in STUDIES:
    (BASE / f"Study.{s['dev']}.md-meta.xml").write_text(study_xml(s))

# CMT record fullName is limited to 40 chars (the dev name part after "Study_Exclusion_Rule.")
# So we use short study prefixes.
SHORT = {"Terns_MAD_T3": "TernsT3", "MBX_MAD_Part_B": "MBX_B", "Regeneron_RG1033_Part_B": "Regen_B"}
for r in EXCLUSION_RULES:
    study_dev, suffix = r[0], r[1]
    short_prefix = SHORT.get(study_dev, study_dev[:10])
    dev_name = f"{short_prefix}_{suffix}"
    if len(dev_name) > 40:
        raise ValueError(f"Dev name too long: {dev_name} ({len(dev_name)} chars)")
    fname = f"Study_Exclusion_Rule.{dev_name}.md-meta.xml"
    # Also need short label <=40
    rule_record = r
    (BASE / fname).write_text(rule_xml_with_dev(*r, dev_short=dev_name))

print(f"Wrote {len(STUDIES)} studies + {len(EXCLUSION_RULES)} exclusion rules")
