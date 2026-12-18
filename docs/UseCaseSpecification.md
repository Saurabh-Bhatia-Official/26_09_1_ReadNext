# ReadNext — Use Case Specification

## Purpose
Describe interactions between actors and ReadNext in a consistent, testable format.

## Actors
- Reader / end user
- Application administrator, only where an admin role exists
- Authentication provider, if external authentication is configured
- Backend/API service, where online features are enabled
- Operating system file picker and document storage

## Use case template
- ID:
- Name:
- Primary actor:
- Preconditions:
- Trigger:
- Main success flow:
- Alternate flows:
- Failure conditions:
- Postconditions:
- Related requirements:
- Related test cases:

## Example: Import a document
**ID:** RN-UC-001

**Preconditions:** ReadNext is installed and the user can access a supported file.

**Trigger:** The user chooses Import.

**Main flow:**
1. The user selects a file through the supported system picker.
2. ReadNext validates the file and its format.
3. ReadNext stores or references the file according to the storage design.
4. The library is updated.
5. The user receives confirmation.

**Alternate and failure flows:** Permission denied; file unavailable; unsupported format; corrupt file; insufficient storage; duplicate detected.

**Postcondition:** A valid imported document appears in the library and can be opened.

## Additional use cases
Document opening, folder creation, tagging, bookmarking, annotation, search, offline reading, synchronization, export, account deletion, and support request submission. Include only use cases supported by the actual product.
