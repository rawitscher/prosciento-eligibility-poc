import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import screenPatient from '@salesforce/apex/EligibilityScreeningController.screenPatient';

export default class EligibilityScreening extends LightningElement {
    @api recordId;

    isLoading = false;
    hasRun = false;
    patientName;
    verdicts = [];
    dataGaps = [
        'Blood/plasma donation history (not tracked in Salesforce)',
        'Smoking/nicotine use frequency (not fully tracked)',
        'Cannabis/THC use frequency (not tracked)'
    ];
    errorMessage;

    get hasResults() {
        return this.hasRun && this.verdicts && this.verdicts.length > 0;
    }

    get buttonLabel() {
        if (this.isLoading) return 'Screening…';
        return this.hasRun ? 'Re-run Screening' : 'Screen for Eligibility';
    }

    get buttonIcon() {
        return this.hasRun ? 'utility:refresh' : 'utility:einstein';
    }

    get summaryHeader() {
        if (!this.hasResults) return null;
        const eligible = this.verdicts.filter(v => v.status === 'Likely Eligible').length;
        const verify = this.verdicts.filter(v => v.status === 'Needs Recruiter Verification').length;
        const disq = this.verdicts.filter(v => v.status === 'Disqualified').length;
        return { eligible, verify, disq, total: this.verdicts.length };
    }

    // Top-ranked study (verdicts are already sorted best-first) — drives the banner.
    get bestMatch() {
        if (!this.hasResults) return null;
        const top = this.verdicts[0];
        if (!top || (top.disqualifiers && top.disqualifiers.length > 0)) return null;
        return top;
    }

    async handleScreen() {
        this.isLoading = true;
        this.errorMessage = null;
        try {
            const result = await screenPatient({ patientId: this.recordId });
            if (!result.isSuccess) {
                this.errorMessage = result.errorMessage || 'Screening failed.';
                this.hasRun = false;
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Screening failed',
                    message: this.errorMessage,
                    variant: 'error'
                }));
                return;
            }
            this.patientName = result.patientName;
            const ranked = [...(result.verdicts || [])].sort(
                (a, b) => (b.matchScore || 0) - (a.matchScore || 0)
            );
            this.verdicts = ranked.map((v, idx) => ({
                ...v,
                rank: idx + 1,
                scoreText: `${v.matchScore == null ? 0 : v.matchScore}% match`,
                scoreBar: this.scoreBar(v.matchScore),
                scoreBarClass: this.scoreBarClass(v.status),
                passCount: v.passes ? v.passes.length : 0,
                warnCount: v.warnings ? v.warnings.length : 0,
                disqCount: v.disqualifiers ? v.disqualifiers.length : 0,
                statusClass: this.statusClass(v.status),
                statusBadge: this.statusBadge(v.status),
                statusIconName: this.statusIconName(v.status),
                hasPasses: v.passes && v.passes.length > 0,
                hasWarnings: v.warnings && v.warnings.length > 0,
                hasDisqualifiers: v.disqualifiers && v.disqualifiers.length > 0,
                _key: v.studyCode || v.studyName
            }));
            this.hasRun = true;

            // Soft success toast
            const h = this.summaryHeader;
            this.dispatchEvent(new ShowToastEvent({
                title: 'Eligibility screening complete',
                message: `${h.eligible} eligible · ${h.verify} need verification · ${h.disq} disqualified`,
                variant: 'success'
            }));
        } catch (e) {
            this.errorMessage = (e && e.body && e.body.message) || (e && e.message) || 'Unknown error.';
            this.dispatchEvent(new ShowToastEvent({
                title: 'Screening failed',
                message: this.errorMessage,
                variant: 'error'
            }));
        } finally {
            this.isLoading = false;
        }
    }

    statusClass(status) {
        if (status === 'Likely Eligible') return 'verdict-card verdict-eligible';
        if (status === 'Disqualified') return 'verdict-card verdict-disqualified';
        return 'verdict-card verdict-verify';
    }
    statusBadge(status) {
        if (status === 'Likely Eligible') return 'slds-theme_success';
        if (status === 'Disqualified') return 'slds-theme_error';
        return 'slds-theme_warning';
    }
    statusIconName(status) {
        if (status === 'Likely Eligible') return 'utility:success';
        if (status === 'Disqualified') return 'utility:error';
        return 'utility:warning';
    }

    // Build 10 segments so the template can render a visual confidence bar.
    scoreBar(score) {
        const pct = score == null ? 0 : score;
        const filled = Math.max(0, Math.min(10, Math.round(pct / 10)));
        const segments = [];
        for (let i = 0; i < 10; i++) {
            segments.push({
                key: i,
                segClass: i < filled ? 'score-seg score-seg_filled' : 'score-seg'
            });
        }
        return segments;
    }
    scoreBarClass(status) {
        if (status === 'Likely Eligible') return 'score-bar score-bar_eligible';
        if (status === 'Disqualified') return 'score-bar score-bar_disq';
        return 'score-bar score-bar_verify';
    }
}
