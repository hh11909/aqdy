import io
import pytest
import uuid
from datetime import datetime
from unittest.mock import MagicMock, patch

from firebase_admin import auth as fb_auth

from app.features.chat.models import Chat, Message, Job, Analysis
from app.features.chat.services import JobRunner


@pytest.fixture(autouse=True)
def mock_gemini_service():
    with patch("app.features.chat.routes.gemini_service") as mock:
        yield mock


@pytest.fixture(autouse=True)
def run_jobs_inline():
    """Jobs run in a background thread in production; run them inline here so tests are deterministic."""
    with patch.object(JobRunner, "start", side_effect=lambda job_id, gs=None: JobRunner.run_job(job_id, gs)) as mock:
        yield mock


@pytest.fixture
def mock_session():
    with patch("app.features.chat.routes.session") as mock:
        with patch("app.features.chat.services.db", mock):
            mock.execute.return_value.rowcount = 1  # the job claim (queued -> running) succeeds
            yield mock


@pytest.fixture
def mock_files_service():
    with patch("app.features.chat.routes.FilesService") as mock:
        mock.validate_and_save_file.return_value = "/tmp/fake_path"
        mock.MAX_FILES_COUNT = 10
        yield mock


def _mock_get(mock_session, job, chat, user_message):
    """db.get returns a different object depending on the model class."""

    def _get(cls, ident):
        if cls is Job:
            return job
        if cls is Chat:
            return chat
        if cls is Message:
            return user_message
        return None

    mock_session.get.side_effect = _get


def _mock_execute(mock_session, analysis, history, assistant=None):
    """db.execute(...).scalars().first() -> analysis; .all() -> history."""
    scalars = mock_session.execute.return_value.scalars
    scalars.return_value.first.return_value = analysis
    scalars.return_value.all.return_value = history or []
    return scalars


def test_create_chat_success(client, mock_session, mock_files_service, mock_gemini_service, fake_firebase, auth_header):
    def mock_add(obj):
        if not hasattr(obj, "id") or obj.id is None:
            obj.id = uuid.uuid4()

    mock_session.add.side_effect = mock_add
    mock_gemini_service.analyze_contract.return_value = {
        "schema_version": 1,
        "prompt_version": "v1",
        "contract_title": "Test Contract",
        "contract_type": "employment",
        "contract_language": "en",
        "user_side": "employee",
        "risk_level": "caution",
        "summary": "A test contract.",
        "parties": [],
        "party_balance": {"favors": "balanced", "reason": "even"},
        "flagged_clauses": [],
        "key_dates": [],
        "explanation_md": "Explanation.",
    }

    chat_id = uuid.uuid4()
    message_id = uuid.uuid4()
    job_id = uuid.uuid4()
    analysis_id = uuid.uuid4()

    mock_chat = Chat(id=chat_id, user_id="user-1", title="New Chat")
    mock_user_message = Message(id=message_id, chat_id=chat_id, role="user", text="Please analyze this contract", created_at=datetime(2026, 12, 18, 10, 0, 0))
    mock_job = Job(id=job_id, user_id="user-1", chat_id=chat_id, message_id=message_id, kind="analysis", file_paths="/tmp/fake_path")
    mock_analysis = Analysis(id=analysis_id, chat_id=chat_id, message_id=message_id, schema_version="1", prompt_version="v1", data={}, risk_level="caution", contract_type="employment")

    _mock_get(mock_session, mock_job, mock_chat, mock_user_message)
    mock_session.execute.return_value.scalars.return_value.first.return_value = mock_analysis

    data = {
        "text": "Please analyze this contract",
        "files": (io.BytesIO(b"%PDF-1.4 test contract content"), "contract.pdf")
    }

    response = client.post("/v1/chats", data=data, content_type="multipart/form-data",
                           headers=auth_header)
    assert response.status_code == 202
    json_data = response.get_json()
    assert "chat_id" in json_data
    assert "message_id" in json_data
    assert "job_id" in json_data
    assert json_data["kind"] == "analysis"

    assert mock_files_service.validate_and_save_file.called
    assert mock_session.commit.called
    mock_gemini_service.analyze_contract.assert_called_once()


def test_create_chat_analysis_ai_failed(client, mock_session, mock_files_service, mock_gemini_service, fake_firebase, auth_header):
    def mock_add(obj):
        if not hasattr(obj, "id") or obj.id is None:
            obj.id = uuid.uuid4()

    mock_session.add.side_effect = mock_add
    mock_gemini_service.analyze_contract.side_effect = Exception("AI down")

    chat_id = uuid.uuid4()
    message_id = uuid.uuid4()
    job_id = uuid.uuid4()

    mock_chat = Chat(id=chat_id, user_id="user-1", title="New Chat")
    mock_user_message = Message(id=message_id, chat_id=chat_id, role="user", text="Please analyze this contract", created_at=datetime(2026, 12, 18, 10, 0, 0))
    mock_job = Job(id=job_id, user_id="user-1", chat_id=chat_id, message_id=message_id, kind="analysis", file_paths="/tmp/fake_path")

    _mock_get(mock_session, mock_job, mock_chat, mock_user_message)

    data = {
        "text": "Please analyze this contract",
        "files": (io.BytesIO(b"%PDF-1.4 test contract content"), "contract.pdf")
    }

    response = client.post("/v1/chats", data=data, content_type="multipart/form-data",
                           headers=auth_header)
    assert response.status_code == 202
    json_data = response.get_json()
    assert json_data["kind"] == "analysis"
    # AI failure marks the job failed instead of leaving it queued.
    assert mock_job.status == "failed"
    assert mock_job.error_code == "ai_failed"


def test_create_chat_no_token_401(client, fake_firebase):
    data = {
        "text": "Please analyze this contract",
        "files": (io.BytesIO(b"%PDF-1.4 test contract content"), "contract.pdf")
    }
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data")
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def test_create_chat_bad_token_401(client, fake_firebase):
    fake_firebase.raise_next(fb_auth.InvalidIdTokenError("bad token"))
    headers = {"Authorization": "Bearer bad-token"}
    data = {
        "text": "Please analyze this contract",
        "files": (io.BytesIO(b"%PDF-1.4 test contract content"), "contract.pdf")
    }
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data",
                           headers=headers)
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def test_create_chat_no_files(client, fake_firebase, auth_header):
    data = {
        "text": "Hello without files"
    }
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data",
                           headers=auth_header)
    assert response.status_code == 400
    assert response.get_json()["error"]["code"] == "validation_failed"


def test_post_message_no_token_401(client, fake_firebase):
    chat_id = uuid.uuid4()
    data = {
        "text": "What does section 5 mean?"
    }
    response = client.post(f"/v1/chats/{chat_id}/messages", data=data,
                           content_type="multipart/form-data")
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def test_post_message_bad_token_401(client, fake_firebase):
    fake_firebase.raise_next(fb_auth.InvalidIdTokenError("bad token"))
    chat_id = uuid.uuid4()
    headers = {"Authorization": "Bearer bad-token"}
    data = {
        "text": "What does section 5 mean?"
    }
    response = client.post(f"/v1/chats/{chat_id}/messages", data=data,
                           content_type="multipart/form-data", headers=headers)
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def test_post_message_follow_up(client, mock_session, mock_gemini_service, mock_files_service, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    message_id = uuid.uuid4()
    job_id = uuid.uuid4()

    mock_chat = Chat(id=chat_id, user_id="user-1", title="Test Chat")
    mock_user_message = Message(id=message_id, chat_id=chat_id, role="user", text="What does section 5 mean?", created_at=datetime(2026, 12, 18, 10, 0, 0))
    mock_job = Job(id=job_id, user_id="user-1", chat_id=chat_id, message_id=message_id, kind="follow_up")

    def mock_add(obj):
        if not hasattr(obj, "id") or obj.id is None:
            obj.id = uuid.uuid4()

    mock_session.add.side_effect = mock_add
    _mock_get(mock_session, mock_job, mock_chat, mock_user_message)
    mock_analysis = type("Analysis", (), {"data": {"schema_version": 1, "contract_title": "test"}})()
    _mock_execute(mock_session, mock_analysis, [mock_user_message])
    mock_gemini_service.follow_up.return_value = "markdown answer"

    data = {
        "text": "What does section 5 mean?"
    }
    response = client.post(f"/v1/chats/{chat_id}/messages", data=data, content_type="multipart/form-data",
                           headers=auth_header)

    assert response.status_code == 202
    json_data = response.get_json()
    assert json_data["kind"] == "follow_up"
    assert json_data["chat_id"] == str(chat_id)
    assert mock_session.commit.called
    mock_gemini_service.follow_up.assert_called_once()


def test_post_message_follow_up_no_analysis(client, mock_session, mock_gemini_service, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    message_id = uuid.uuid4()
    job_id = uuid.uuid4()

    mock_chat = Chat(id=chat_id, user_id="user-1", title="Test Chat")
    mock_user_message = Message(id=message_id, chat_id=chat_id, role="user", text="What does section 5 mean?", created_at=datetime(2026, 12, 18, 10, 0, 0))
    mock_job = Job(id=job_id, user_id="user-1", chat_id=chat_id, message_id=message_id, kind="follow_up")

    def mock_add(obj):
        if not hasattr(obj, "id") or obj.id is None:
            obj.id = uuid.uuid4()

    mock_session.add.side_effect = mock_add
    _mock_get(mock_session, mock_job, mock_chat, mock_user_message)
    # No analysis stored: scalars().first() returns None.
    mock_session.execute.return_value.scalars.return_value.first.return_value = None
    mock_session.execute.return_value.scalars.return_value.all.return_value = []

    data = {
        "text": "What does section 5 mean?"
    }
    response = client.post(f"/v1/chats/{chat_id}/messages", data=data, content_type="multipart/form-data",
                           headers=auth_header)

    assert response.status_code == 202
    json_data = response.get_json()
    assert json_data["kind"] == "follow_up"
    # follow_up ran but failed (no analysis): job marked failed, no assistant message saved.
    mock_gemini_service.follow_up.assert_not_called()


def test_post_message_analysis(client, mock_session, mock_files_service, mock_gemini_service, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    message_id = uuid.uuid4()
    job_id = uuid.uuid4()

    mock_chat = Chat(id=chat_id, user_id="user-1", title="Test Chat")
    mock_user_message = Message(id=message_id, chat_id=chat_id, role="user", text=None)
    mock_job = Job(id=job_id, user_id="user-1", chat_id=chat_id, message_id=message_id, kind="analysis",
                   file_paths="/tmp/fake_path")

    def mock_add(obj):
        if not hasattr(obj, "id") or obj.id is None:
            obj.id = uuid.uuid4()

    mock_session.add.side_effect = mock_add
    _mock_get(mock_session, mock_job, mock_chat, mock_user_message)
    mock_gemini_service.analyze_contract.return_value = {"risk_level": "safe", "contract_type": "other"}

    data = {
        "text": "Please analyze",
        "files": (io.BytesIO(b"%PDF-1.4 test"), "contract.pdf")
    }
    with patch("app.features.chat.services.FilesService.cleanup_file") as cleanup:
        response = client.post(f"/v1/chats/{chat_id}/messages", data=data, content_type="multipart/form-data",
                               headers=auth_header)

    assert response.status_code == 202
    json_data = response.get_json()
    assert json_data["kind"] == "analysis"
    # The analysis job gets the saved file paths and runs (it used to stay queued forever).
    added_jobs = [c.args[0] for c in mock_session.add.call_args_list if isinstance(c.args[0], Job)]
    assert added_jobs[0].file_paths == "/tmp/fake_path"
    mock_gemini_service.analyze_contract.assert_called_once_with(["/tmp/fake_path"], "")
    assert mock_job.status == "completed"
    cleanup.assert_called_once_with("/tmp/fake_path")


def test_create_chat_too_many_files_400(client, mock_session, mock_files_service, fake_firebase, auth_header):
    data = {"files": [(io.BytesIO(b"%PDF-1.4"), f"c{i}.pdf") for i in range(11)]}
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data", headers=auth_header)
    assert response.status_code == 400
    assert response.get_json()["error"]["code"] == "validation_failed"
    mock_files_service.validate_and_save_file.assert_not_called()


def test_create_chat_invalid_file_type_415(client, mock_session, fake_firebase, auth_header):
    data = {"files": (io.BytesIO(b"PK\x03\x04 not a contract"), "contract.docx")}
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data", headers=auth_header)
    assert response.status_code == 415
    assert response.get_json()["error"]["code"] == "invalid_file_type"
    mock_session.add.assert_not_called()


def test_create_chat_bad_file_cleans_up_saved_ones(client, mock_session, mock_files_service, fake_firebase, auth_header):
    from app.features.chat.services import FileValidationError

    mock_files_service.validate_and_save_file.side_effect = [
        "/tmp/first", FileValidationError("too big", 413, "file_too_large"),
    ]
    data = {"files": [(io.BytesIO(b"%PDF-1.4"), "a.pdf"), (io.BytesIO(b"%PDF-1.4"), "b.pdf")]}
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data", headers=auth_header)
    assert response.status_code == 413
    assert response.get_json()["error"]["code"] == "file_too_large"
    mock_files_service.cleanup_file.assert_called_once_with("/tmp/first")


def test_create_chat_starts_job_after_commit(client, mock_session, mock_files_service, run_jobs_inline,
                                             fake_firebase, auth_header):
    order = []
    mock_session.commit.side_effect = lambda: order.append("commit")
    run_jobs_inline.side_effect = lambda job_id, gs=None: order.append("start")
    mock_session.add.side_effect = lambda obj: setattr(obj, "id", obj.id or uuid.uuid4())
    data = {"files": (io.BytesIO(b"%PDF-1.4"), "contract.pdf")}
    response = client.post("/v1/chats", data=data, content_type="multipart/form-data", headers=auth_header)
    assert response.status_code == 202
    assert order[-1] == "start" and "commit" in order


def test_stream_job_events_no_token_401(client, fake_firebase):
    job_id = uuid.uuid4()
    response = client.get(f"/v1/jobs/{job_id}/events")
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def test_stream_job_events_unknown_job_404(client, mock_session, fake_firebase, auth_header):
    job_id = uuid.uuid4()
    mock_session.get.side_effect = lambda cls, ident: None
    response = client.get(f"/v1/jobs/{job_id}/events", headers=auth_header)
    assert response.status_code == 404
    assert response.get_json()["error"]["code"] == "not_found"


def test_stream_job_events_other_user_job_404(client, mock_session, fake_firebase, auth_header):
    job_id = uuid.uuid4()
    mock_job = Job(id=job_id, user_id="user-2", chat_id=uuid.uuid4(), message_id=uuid.uuid4(), kind="analysis")
    mock_session.get.side_effect = lambda cls, ident: mock_job if cls is Job else None
    response = client.get(f"/v1/jobs/{job_id}/events", headers=auth_header)
    assert response.status_code == 404
    assert response.get_json()["error"]["code"] == "not_found"


def _sse_events(body):
    """[(event, data)] from an SSE body."""
    import json
    events = []
    for block in body.strip().split("\n\n"):
        lines = dict(line.split(": ", 1) for line in block.splitlines())
        events.append((lines["event"], json.loads(lines["data"])))
    return events


def _stream(client, mock_session, auth_header, job, result):
    mock_session.get.side_effect = lambda cls, ident: {Job: job, Message: result}.get(cls)
    mock_session.execute.return_value.scalars.return_value.first.return_value = result
    response = client.get(f"/v1/jobs/{job.id}/events", headers=auth_header)
    assert response.status_code == 200
    return _sse_events(response.get_data(as_text=True))
def test_stream_job_events_own_job_200(client, mock_session, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    job_id = uuid.uuid4()
    assistant_id = uuid.uuid4()

    mock_job = Job(id=job_id, user_id="user-1", chat_id=chat_id, message_id=job_id, kind="follow_up")
    mock_job.status = "completed"
    mock_job.result_message_id = assistant_id

    mock_assistant = Message(id=assistant_id, chat_id=chat_id, role="assistant", kind="follow_up",
                             text="part one part two")

    mock_session.get.side_effect = lambda cls, ident: mock_job if cls is Job else mock_assistant
    mock_session.execute.return_value.scalars.return_value.first.return_value = mock_assistant

    events = _stream(client, mock_session, auth_header, mock_job, mock_assistant)
    assert events == [
        ("answer", {"md": "part one part two"}),
        ("done", {"message_id": str(assistant_id)}),
    ]


def test_get_chat_own_200(client, mock_session, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    user_message_id = uuid.uuid4()
    analysis_message_id = uuid.uuid4()
    analysis_id = uuid.uuid4()

    mock_chat = Chat(
        id=chat_id, user_id="user-1", title="New Chat",
        created_at=datetime(2026, 12, 18, 9, 0, 0),
    )
    m_user = Message(
        id=user_message_id, chat_id=chat_id, role="user",
        text="Analyze this", file_count=1,
        created_at=datetime(2026, 12, 18, 9, 1, 0), kind=None,
    )
    m_analysis = Message(
        id=analysis_message_id, chat_id=chat_id, role="assistant",
        kind="analysis", text=None, file_count=0,
        created_at=datetime(2026, 12, 18, 9, 2, 0),
    )

    def mock_get(cls, ident):
        if cls is Chat:
            return mock_chat
        return None

    mock_session.get.side_effect = mock_get

    msg_scalars = MagicMock()
    msg_scalars.all.return_value = [m_user, m_analysis]
    msg_result = MagicMock()
    msg_result.scalars.return_value = msg_scalars

    analysis_result = MagicMock()
    analysis_result.all.return_value = [(analysis_message_id, analysis_id)]

    job_scalars = MagicMock()
    job_scalars.first.return_value = None
    job_result = MagicMock()
    job_result.scalars.return_value = job_scalars

    mock_session.execute.side_effect = [msg_result, analysis_result, job_result]

    response = client.get(f"/v1/chats/{chat_id}", headers=auth_header)
    assert response.status_code == 200
    data = response.get_json()
    assert data["chat_id"] == str(chat_id)
    assert data["title"] == "New Chat"
    assert data["pending_job_id"] is None
    assert len(data["messages"]) == 2
    assert data["messages"][0]["role"] == "user"
    assert data["messages"][0]["text"] == "Analyze this"
    assert data["messages"][0]["file_count"] == 1
    assert "kind" not in data["messages"][0]
    assert data["messages"][1]["role"] == "assistant"
    assert data["messages"][1]["kind"] == "analysis"
    assert data["messages"][1]["analysis_id"] == str(analysis_id)


def test_get_chat_pending_job(client, mock_session, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    job_id = uuid.uuid4()

    mock_chat = Chat(id=chat_id, user_id="user-1", title="Chat",
                     created_at=datetime(2026, 12, 18, 9, 0, 0))
    pending_job = Job(id=job_id, user_id="user-1", chat_id=chat_id,
                      message_id=uuid.uuid4(), kind="analysis", status="queued")

    def mock_get(cls, ident):
        if cls is Chat:
            return mock_chat
        return None

    mock_session.get.side_effect = mock_get

    empty_scalars = MagicMock()
    empty_scalars.all.return_value = []
    empty_result = MagicMock()
    empty_result.scalars.return_value = empty_scalars
    empty_result.all.return_value = []

    job_scalars = MagicMock()
    job_scalars.first.return_value = pending_job
    job_result = MagicMock()
    job_result.scalars.return_value = job_scalars

    mock_session.execute.side_effect = [empty_result, empty_result, job_result]

    response = client.get(f"/v1/chats/{chat_id}", headers=auth_header)
    assert response.status_code == 200
    data = response.get_json()
    assert data["pending_job_id"] == str(job_id)


def test_get_chat_missing_404(client, mock_session, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    mock_session.get.side_effect = lambda cls, ident: None
    response = client.get(f"/v1/chats/{chat_id}", headers=auth_header)
    assert response.status_code == 404
    assert response.get_json()["code"] == "not_found"


def test_get_chat_other_user_404(client, mock_session, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    mock_chat = Chat(id=chat_id, user_id="user-2", title="Other")
    mock_session.get.side_effect = lambda cls, ident: mock_chat if cls is Chat else None
    response = client.get(f"/v1/chats/{chat_id}", headers=auth_header)
    assert response.status_code == 404
    assert response.get_json()["code"] == "not_found"


def test_get_chat_no_token_401(client, fake_firebase):
    response = client.get(f"/v1/chats/{uuid.uuid4()}")
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def test_get_analysis_own_200(client, mock_session, fake_firebase, auth_header):
    chat_id = uuid.uuid4()
    analysis_id = uuid.uuid4()

    mock_analysis = Analysis(
        id=analysis_id, chat_id=chat_id, message_id=uuid.uuid4(),
        schema_version="1", prompt_version="v1",
        data={"risk_level": "caution", "contract_title": "T"},
        risk_level="caution", contract_type="employment",
        created_at=datetime(2026, 12, 18, 9, 0, 0),
    )
    mock_chat = Chat(id=chat_id, user_id="user-1", title="Chat")

    def mock_get(cls, ident):
        if cls is Analysis:
            return mock_analysis
        if cls is Chat:
            return mock_chat
        return None

    mock_session.get.side_effect = mock_get

    response = client.get(f"/v1/analyses/{analysis_id}", headers=auth_header)
    assert response.status_code == 200
    data = response.get_json()
    assert data["analysis_id"] == str(analysis_id)
    assert data["chat_id"] == str(chat_id)
    assert data["schema_version"] == "1"
    assert data["prompt_version"] == "v1"
    assert data["data"] == {"risk_level": "caution", "contract_title": "T"}
    assert data["risk_level"] == "caution"
    assert data["contract_type"] == "employment"


def test_get_analysis_missing_404(client, mock_session, fake_firebase, auth_header):
    analysis_id = uuid.uuid4()
    mock_session.get.side_effect = lambda cls, ident: None
    response = client.get(f"/v1/analyses/{analysis_id}", headers=auth_header)
    assert response.status_code == 404
    assert response.get_json()["code"] == "not_found"


def test_get_analysis_other_user_404(client, mock_session, fake_firebase, auth_header):
    analysis_id = uuid.uuid4()
    mock_analysis = Analysis(
        id=analysis_id, chat_id=uuid.uuid4(), message_id=uuid.uuid4(),
        schema_version="1", prompt_version="v1", data={},
        risk_level="safe", contract_type="rental",
    )
    mock_chat = Chat(id=mock_analysis.chat_id, user_id="user-2", title="Other")

    def mock_get(cls, ident):
        if cls is Analysis:
            return mock_analysis
        if cls is Chat:
            return mock_chat
        return None

    mock_session.get.side_effect = mock_get
    response = client.get(f"/v1/analyses/{analysis_id}", headers=auth_header)
    assert response.status_code == 404
    assert response.get_json()["code"] == "not_found"


def test_get_analysis_no_token_401(client, fake_firebase):
    response = client.get(f"/v1/analyses/{uuid.uuid4()}")
    assert response.status_code == 401
    assert response.get_json()["error"]["code"] == "unauthorized"


def _ended_job(kind, status="completed", error_code=None):
    job = Job(id=uuid.uuid4(), user_id="user-1", chat_id=uuid.uuid4(), message_id=uuid.uuid4(), kind=kind,
              created_at=datetime(2026, 12, 18, 10, 0, 0))
    job.status = status
    job.error_code = error_code
    return job


def test_stream_follow_up_answer_then_done(client, mock_session, fake_firebase, auth_header):
    job = _ended_job("follow_up")
    assistant = Message(id=uuid.uuid4(), chat_id=job.chat_id, role="assistant", kind="follow_up",
                        text="x" * 250)
    job.result_message_id = assistant.id
    events = _stream(client, mock_session, auth_header, job, assistant)
    assert events == [
        ("answer", {"md": "x" * 200}),
        ("answer", {"md": "x" * 50}),
        ("done", {"message_id": str(assistant.id)}),
    ]


def test_stream_analysis_contract_events(client, mock_session, fake_firebase, auth_header):
    job = _ended_job("analysis")
    clause = {"title": "t", "quote": "q", "issue": "i", "suggestion": "s", "severity": "high", "category": "penalty"}
    data = {
        "schema_version": 1, "prompt_version": "analysis-1", "contract_title": "عقد إيجار",
        "contract_type": "rental", "contract_language": "ar", "user_side": None, "risk_level": "danger",
        "summary": "s", "parties": [], "party_balance": {"favors": "balanced", "reason": "r"},
        "flagged_clauses": [clause, clause], "key_dates": [{"label": "l", "date": "2027-01-01", "kind": "end"}],
        "explanation_md": "e" * 201,
    }
    analysis = Analysis(id=uuid.uuid4(), chat_id=job.chat_id, message_id=uuid.uuid4(), data=data)
    job.result_message_id = analysis.message_id
    events = _stream(client, mock_session, auth_header, job, analysis)

    assert [e for e, _ in events] == ["risk", "clause", "clause", "key_dates", "explanation", "explanation", "done"]
    assert events[0][1] == {k: data[k] for k in (
        "contract_title", "contract_type", "contract_language", "user_side",
        "risk_level", "summary", "parties", "party_balance")}
    assert events[1][1] == clause
    assert events[3][1] == {"key_dates": data["key_dates"]}
    assert events[4][1]["md"] + events[5][1]["md"] == "e" * 201
    assert events[6][1] == {"analysis_id": str(analysis.id), "message_id": str(analysis.message_id)}


def test_stream_failed_job_sends_error(client, mock_session, fake_firebase, auth_header):
    job = _ended_job("analysis", status="failed", error_code="ai_failed")
    events = _stream(client, mock_session, auth_header, job, None)
    assert events == [("error", {"code": "ai_failed", "message": "Job failed"})]


def test_stream_stale_job_fails_with_internal(client, mock_session, fake_firebase, auth_header):
    job = _ended_job("analysis", status="running")
    job.updated_at = datetime(2026, 1, 1, 0, 0, 0)  # long ago: its process died
    with patch("app.features.chat.services.db", mock_session):
        events = _stream(client, mock_session, auth_header, job, None)
    assert job.status == "failed"
    assert events == [("error", {"code": "internal", "message": "Job failed"})]
