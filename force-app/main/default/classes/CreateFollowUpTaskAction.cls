/**
 * Agentforce agent action: create a follow-up task on a case.
 * Guardrails live in code, not only in the agent's instructions:
 *  - due date must be today or within MAX_DAYS_AHEAD days
 *  - subject is required and trimmed to the field length
 *  - the insert runs in user mode, so sharing and field permissions apply
 * Failures come back as a message the agent can relay, never as an unhandled exception.
 */
public with sharing class CreateFollowUpTaskAction {
    @TestVisible
    private static final Integer MAX_DAYS_AHEAD = 30;

    public class Request {
        @InvocableVariable(label='Case ID' description='The case the follow-up belongs to.' required=true)
        public Id caseId;
        @InvocableVariable(
            label='Subject'
            description='Short description of the follow-up, for example "Call customer about refund".'
            required=true
        )
        public String subject;
        @InvocableVariable(
            label='Due Date'
            description='When the follow-up is due. Must be within 30 days. Defaults to tomorrow.'
        )
        public Date dueDate;
    }

    public class Result {
        @InvocableVariable(label='Success' description='True when the task was created.')
        public Boolean success;
        @InvocableVariable(label='Task ID' description='Id of the created task.')
        public Id taskId;
        @InvocableVariable(label='Message' description='Confirmation or the reason the task was not created.')
        public String message;
    }

    @InvocableMethod(
        label='Create Follow-Up Task'
        description='Creates a follow-up task on a case for the current user. Use only when the user explicitly asks for a reminder or follow-up.'
    )
    public static List<Result> create(List<Request> requests) {
        List<Result> results = new List<Result>();
        List<Task> toInsert = new List<Task>();
        List<Integer> positions = new List<Integer>();

        for (Integer i = 0; i < requests.size(); i++) {
            Request r = requests[i];
            Result res = new Result();
            res.success = false;
            results.add(res);

            String validation = validate(r);
            if (validation != null) {
                res.message = validation;
                continue;
            }
            toInsert.add(
                new Task(
                    WhatId = r.caseId,
                    Subject = r.subject.trim().left(255),
                    ActivityDate = r.dueDate == null ? Date.today().addDays(1) : r.dueDate,
                    Priority = 'Normal',
                    Status = 'Not Started',
                    OwnerId = UserInfo.getUserId()
                )
            );
            positions.add(i);
        }

        if (!toInsert.isEmpty()) {
            Database.SaveResult[] saved = Database.insert(toInsert, false, AccessLevel.USER_MODE);
            for (Integer j = 0; j < saved.size(); j++) {
                Result res = results[positions[j]];
                if (saved[j].isSuccess()) {
                    res.success = true;
                    res.taskId = saved[j].getId();
                    res.message = 'Follow-up task created, due ' + toInsert[j].ActivityDate.format() + '.';
                } else {
                    res.message = 'Could not create the task: ' + saved[j].getErrors()[0].getMessage();
                }
            }
        }
        return results;
    }

    @TestVisible
    private static String validate(Request r) {
        if (r == null || r.caseId == null) {
            return 'A case is required.';
        }
        if (String.isBlank(r.subject)) {
            return 'A subject is required.';
        }
        if (r.dueDate != null && (r.dueDate < Date.today() || r.dueDate > Date.today().addDays(MAX_DAYS_AHEAD))) {
            return 'Due date must be between today and ' + MAX_DAYS_AHEAD + ' days from now.';
        }
        return null;
    }
}
