import { LightningElement, wire } from 'lwc';
import getStudies from '@salesforce/apex/StudyCatalogController.getActiveStudies';

export default class StudyCatalog extends LightningElement {
    studies;
    error;

    @wire(getStudies)
    wiredStudies({ data, error }) {
        if (data) {
            this.studies = data.map(s => ({
                ...s,
                ageRange: this._range(s.minAge, s.maxAge),
                bmiRange: this._range(s.minBMI, s.maxBMI),
                hba1cRange: s.requiresHbA1c ? this._range(s.minHbA1c, s.maxHbA1c) + '%' : 'Not required',
                ruleCount: s.exclusionRuleCount,
                badgeClass: this._badgeClass(s.studyName)
            }));
            this.error = null;
        } else if (error) {
            this.error = error.body ? error.body.message : error.message;
            this.studies = null;
        }
    }

    _range(min, max) {
        if (min == null && max == null) return '—';
        return `${min ?? '?'} – ${max ?? '?'}`;
    }
    _badgeClass(name) {
        if (!name) return 'study-badge';
        if (name.includes('Terns')) return 'study-badge badge-terns';
        if (name.includes('MBX')) return 'study-badge badge-mbx';
        if (name.includes('Regeneron')) return 'study-badge badge-regen';
        return 'study-badge';
    }
}
