# Agentforce Service Actions

Three Apex actions for an Agentforce service agent (case triage, case summary, follow-up tasks), with the topic instructions, prompt template and test scenarios needed to wire them up.

> **Representative portfolio project.** Written independently. It is not code from any employer or client, and the routing rules are a simple illustration.

## What it shows

| Area | Where |
| --- | --- |
| `@InvocableMethod` actions whose labels and descriptions are written for the agent's reasoning, not just for admins | all three actions |
| Guardrails enforced in code (30-day due-date limit, required subject, suggest-only triage), not only in prompts | `CreateFollowUpTaskAction`, `CaseTriageAction` |
| User-mode queries and DML, so the agent can only see and change what the user can | `WITH USER_MODE`, `AccessLevel.USER_MODE` |
| Bulk-safe actions (one query for 200 requests, asserted in a test) | `AgentActionsTest.triageIsBulkSafe` |
| Errors returned as messages the agent can relay instead of exceptions | `Result.message`, `Result.found` |
| Topic instructions, prompt template and six test utterances | [docs/agent-setup.md](docs/agent-setup.md) |
| Apex tests: 9 methods covering routing, whole-word matching, bulk, missing records and guardrails | `AgentActionsTest` |

## Flow

```mermaid
flowchart LR
    U[Service agent in console] --> A[Agentforce agent<br/>Topic: Case Assistance]
    A -->|always first| S[Get Case Summary]
    A -->|routing question| T[Triage Case<br/>suggest only]
    A -->|explicit request| F[Create Follow-Up Task<br/>30-day guardrail]
    S & T & F -->|user mode| DB[(Case / Task)]
```

## Setup

```bash
sf org create scratch --definition-file config/project-scratch-def.json --alias agent --set-default
sf project deploy start
sf apex run test --class-names AgentActionsTest --result-format human --wait 10
```

Then, in an org with Agentforce enabled: Setup → Agentforce Agents → open your service agent → add a topic and the three Apex actions as described in `docs/agent-setup.md`, and run the test scenarios in Agent Builder before activating.

## Limitations

- Keyword rules are for illustration; production routing would use Custom Metadata, Einstein classification or the case's own data.
- Queue names are returned, not assigned, by design.

## License

MIT. Author: Mahender Chowdary · [LinkedIn](https://www.linkedin.com/in/mahender-chowdary01/) · [Other projects](https://github.com/itsmahi8519-creator)
