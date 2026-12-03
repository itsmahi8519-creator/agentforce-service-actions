/**
 * Agentforce agent action: return the facts an agent needs to answer questions
 * about a case. Runs in user mode, so the agent only sees what the running user can see,
 * and returns short plain-text fields instead of whole records to keep prompts small.
 */
public with sharing class GetCaseSummaryAction {
    public class Request {
        @InvocableVariable(label='Case ID' description='The Id of the case to summarise.' required=true)
        public Id caseId;
    }

    public class Result {
        @InvocableVariable(label='Found' description='False when the case does not exist or the user cannot access it.')
        public Boolean found;
        @InvocableVariable(label='Case Number' description='Human-readable case number.')
        public String caseNumber;
        @InvocableVariable(label='Status' description='Current case status.')
        public String status;
        @InvocableVariable(label='Priority' description='Current case priority.')
        public String priority;
        @InvocableVariable(label='Age in Days' description='Whole days since the case was opened.')
        public Integer ageDays;
        @InvocableVariable(label='Subject' description='Case subject line.')
        public String subject;
    }

    @InvocableMethod(
        label='Get Case Summary'
        description='Returns status, priority, age and subject for one case. Use before answering any question about a specific case.'
    )
    public static List<Result> summarise(List<Request> requests) {
        Set<Id> ids = new Set<Id>();
        for (Request r : requests) {
            ids.add(r.caseId);
        }
        Map<Id, Case> cases = new Map<Id, Case>(
            [SELECT Id, CaseNumber, Status, Priority, Subject, CreatedDate FROM Case WHERE Id IN :ids WITH USER_MODE]
        );

        List<Result> results = new List<Result>();
        for (Request r : requests) {
            Case c = cases.get(r.caseId);
            Result res = new Result();
            res.found = c != null;
            if (c != null) {
                res.caseNumber = c.CaseNumber;
                res.status = c.Status;
                res.priority = c.Priority;
                res.subject = c.Subject;
                res.ageDays = c.CreatedDate.date().daysBetween(Date.today());
            }
            results.add(res);
        }
        return results;
    }
}
