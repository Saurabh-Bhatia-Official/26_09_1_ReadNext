# ReadNext — Requirements Traceability Matrix

## Purpose
Track each approved requirement from its source through design, implementation, verification, and release.

## Matrix template

| Requirement ID | Requirement | Source | Priority | Design reference | Implementation reference | Test case IDs | Status | Evidence / notes |
|---|---|---|---|---|---|---|---|---|
| RN-REQ-001 | [Requirement] | [PRD / user story] | [P0-P3] | [Document/section] | [Issue/PR] | [TC-xxx] | [Open] | [Evidence] |

## Status values
- Proposed
- Approved
- In design
- In development
- Implemented
- Verified
- Deferred
- Rejected

## Rules
1. Give every approved requirement a unique, stable ID.
2. Every requirement must have at least one verification method.
3. Link changes to code reviews or issue IDs where available.
4. Record unmet requirements and approved deviations explicitly.
5. Update this matrix for every release candidate.

## Coverage measures
- Requirements with linked tests / total approved requirements.
- Requirements verified / total approved requirements.
- Open defects linked to release requirements.

## Approval
Product owner: [Name]
Engineering reviewer: [Name]
QA reviewer: [Name]
Release/version: [Version]
Date: [YYYY-MM-DD]
