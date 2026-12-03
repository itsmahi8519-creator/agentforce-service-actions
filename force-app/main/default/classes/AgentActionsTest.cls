@IsTest
private class AgentActionsTest {
    private static Case newCase(String subject, String description) {
        Case c = new Case(Subject = subject, Description = description, Status = 'New', Origin = 'Web');
        insert c;
        return c;
    }

    private static CaseTriageAction.Result triage(Id caseId) {
        CaseTriageAction.Request req = new CaseTriageAction.Request();
        req.caseId = caseId;
        return CaseTriageAction.triage(new List<CaseTriageAction.Request>{ req })[0];
    }

    @IsTest
    static void triageRoutesFraudFirst() {
        Case c = newCase('Unauthorized charge', 'I see a payment I did not make');
        CaseTriageAction.Result res = triage(c.Id);
        Assert.areEqual('Fraud', res.category);
        Assert.areEqual('High', res.priority);
        Assert.areEqual('Fraud_Review', res.queueName);
    }

    @IsTest
    static void triageMatchesWholeWordsOnly() {
        // "each" contains "ach" and "separate" contains "rate"; neither should route to Payments or Lending.
        Assert.areEqual(
            'General',
            CaseTriageAction.classify('Two separate questions', 'Please answer each one').category
        );
        Assert.areEqual('Payments', CaseTriageAction.classify('ACH transfer missing', null).category);
    }

    @IsTest
    static void triageDefaultsToGeneral() {
        Case c = newCase('Question', 'What are your branch hours?');
        Assert.areEqual('General', triage(c.Id).category);
    }

    @IsTest
    static void triageIsBulkSafe() {
        List<Case> cases = new List<Case>();
        for (Integer i = 0; i < 200; i++) {
            cases.add(new Case(Subject = 'Locked out of app ' + i, Status = 'New', Origin = 'Web'));
        }
        insert cases;
        List<CaseTriageAction.Request> reqs = new List<CaseTriageAction.Request>();
        for (Case c : cases) {
            CaseTriageAction.Request r = new CaseTriageAction.Request();
            r.caseId = c.Id;
            reqs.add(r);
        }
        Test.startTest();
        List<CaseTriageAction.Result> results = CaseTriageAction.triage(reqs);
        Integer queriesUsed = Limits.getQueries();
        Test.stopTest();
        Assert.areEqual(200, results.size());
        Assert.areEqual('Access', results[199].category);
        Assert.areEqual(1, queriesUsed, 'Triage must use a single query for any batch size');
    }

    @IsTest
    static void summaryReturnsFacts() {
        Case c = newCase('Wire transfer pending', null);
        GetCaseSummaryAction.Request req = new GetCaseSummaryAction.Request();
        req.caseId = c.Id;
        GetCaseSummaryAction.Result res = GetCaseSummaryAction.summarise(
            new List<GetCaseSummaryAction.Request>{ req }
        )[0];
        Assert.isTrue(res.found);
        Assert.areEqual('New', res.status);
        Assert.areEqual(0, res.ageDays);
    }

    @IsTest
    static void summaryHandlesMissingCase() {
        Case c = newCase('Temp', null);
        Id deletedId = c.Id;
        delete c;
        GetCaseSummaryAction.Request req = new GetCaseSummaryAction.Request();
        req.caseId = deletedId;
        Assert.isFalse(GetCaseSummaryAction.summarise(new List<GetCaseSummaryAction.Request>{ req })[0].found);
    }

    @IsTest
    static void followUpCreatesTaskWithDefaultDueDate() {
        Case c = newCase('Refund request', null);
        CreateFollowUpTaskAction.Request req = new CreateFollowUpTaskAction.Request();
        req.caseId = c.Id;
        req.subject = '  Call customer about refund  ';
        CreateFollowUpTaskAction.Result res = CreateFollowUpTaskAction.create(
            new List<CreateFollowUpTaskAction.Request>{ req }
        )[0];
        Assert.isTrue(res.success, res.message);
        Task t = [SELECT Subject, ActivityDate, WhatId FROM Task WHERE Id = :res.taskId];
        Assert.areEqual('Call customer about refund', t.Subject);
        Assert.areEqual(Date.today().addDays(1), t.ActivityDate);
        Assert.areEqual(c.Id, t.WhatId);
    }

    @IsTest
    static void followUpRejectsFarFutureDate() {
        Case c = newCase('Refund request', null);
        CreateFollowUpTaskAction.Request req = new CreateFollowUpTaskAction.Request();
        req.caseId = c.Id;
        req.subject = 'Check back';
        req.dueDate = Date.today().addDays(90);
        CreateFollowUpTaskAction.Result res = CreateFollowUpTaskAction.create(
            new List<CreateFollowUpTaskAction.Request>{ req }
        )[0];
        Assert.isFalse(res.success);
        Assert.areEqual(0, [SELECT COUNT() FROM Task]);
    }

    @IsTest
    static void followUpRequiresSubject() {
        CreateFollowUpTaskAction.Request req = new CreateFollowUpTaskAction.Request();
        req.caseId = newCase('x', null).Id;
        req.subject = ' ';
        Assert.areEqual('A subject is required.', CreateFollowUpTaskAction.validate(req));
    }
}
