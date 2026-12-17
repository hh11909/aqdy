# Task Plan — feature/chat/c1-files

## Goal
Implement the chat files service (temp folder, MIME check by content for JPG, PNG, HEIC, PDF only, size and count limits, delete when job ends).

## Scope
- `backend/app/features/chat/services.py` (or files service)
- `backend/tests/features/chat/test_files.py`
- `backend/requirements.txt` (if needed, or use stdlib/existing)
- `docs/tasks/feature/chat/c1-files.md`

## TODO
- [x] Write unit tests for MIME validation (JPG, PNG, HEIC, PDF allowed; others rejected), size limits, count limits, and temp folder cleanup.
- [x] Implement `FilesService` supporting secure temp storage and validation.
- [x] Run `pytest` inside `backend/` and confirm all tests pass.
- [ ] Commit and push branch.
