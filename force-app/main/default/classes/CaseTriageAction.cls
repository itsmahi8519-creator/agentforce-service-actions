/**
 * Agentforce agent action: suggest category, priority and queue for a case.
 *
 * Agentforce reads the InvocableMethod / InvocableVariable labels and descriptions
 * to decide when to call the action and how to use its outputs, so they are written
 * as instructions, not just names. The action only suggests; it never updates the case.
 * Rules are deliberately simple keyword rules for the sample; production would use
 * Custom Metadata or a prediction model.
 */
public with sharing class CaseTriageAction {
    public class Request {
        @InvocableVariable(label='Case ID' description='The Id of the case to triage.' required=true)
        public Id caseId;
    }

    public class Result {
        @InvocableVariable(
            label='Category'
            description='Suggested category: Fraud, Payments, Access, Lending or General.'
        )
        public String category;
        @InvocableVariable(label='Priority' description='Suggested priority: High, Medium or Low.')
        public String priority;
        @InvocableVariable(label='Queue' description='Developer name of the suggested queue.')
        public String queueName;
        @InvocableVariable(
            label='Reason'
            description='One sentence explaining the suggestion, safe to show the agent user.'
        )
        public String reason;
    }

    @TestVisible
    private static final List<List<String>> RULES = new List<List<String>>{
        // category, priority, queue, keywords (pipe-separated)
        new List<String>{ 'Fraud', 'High', 'Fraud_Review', 'fraud|unauthorized|stolen|scam|not me' },
        new List<String>{
            'Access',
            'High',
            'Digital_Support',
            'locked out|password|cannot log in|can\'t log in|2fa|mfa'
        },
        new List<String>{ 'Payments', 'Medium', 'Payments_Support', 'payment|transfer|wire|ach|declined|refund' },
        new List<String>{ 'Lending', 'Medium', 'Lending_Support', 'loan|mortgage|rate|application|underwriting' }
    };

    @InvocableMethod(
        label='Triage Case'
        description='Suggests a category, priority and queue for a support case based on its subject and description. Use when the user asks how a case should be routed or prioritised. Does not change the case.'
    )
    public static List<Result> triage(List<Request> requests) {
        Set<Id> ids = new Set<Id>();
        for (Request r : requests) {
            ids.add(r.caseId);
        }
        Map<Id, Case> cases = new Map<Id, Case>(
            [SELECT Id, Subject, Description FROM Case WHERE Id IN :ids WITH USER_MODE]
        );

        List<Result> results = new List<Result>();
        for (Request r : requests) {
            Case c = cases.get(r.caseId);
            results.add(c == null ? notFound() : classify(c.Subject, c.Description));
        }
        return results;
    }

    @TestVisible
    private static Result classify(String subject, String description) {
        String text = ((subject == null ? '' : subject) + ' ' + (description == null ? '' : description)).toLowerCase();
        for (List<String> rule : RULES) {
            // Whole-word match, so "ach" does not match "each" and "rate" does not match "separate".
            Matcher m = Pattern.compile('\\b(' + rule[3] + ')\\b').matcher(text);
            if (m.find()) {
                Result res = new Result();
                res.category = rule[0];
                res.priority = rule[1];
                res.queueName = rule[2];
                res.reason = 'Matched "' + m.group(1) + '", which maps to ' + rule[0] + '.';
                return res;
            }
        }
        Result res = new Result();
        res.category = 'General';
        res.priority = 'Low';
        res.queueName = 'General_Support';
        res.reason = 'No specific keywords found; routed to general support.';
        return res;
    }

    private static Result notFound() {
        Result res = new Result();
        res.reason = 'Case not found or you do not have access to it.';
        return res;
    }
}
