import io
import pytest
from werkzeug.datastructures import FileStorage
from app.features.chat.services import FilesService, FileValidationError

def test_png_allowed():
    png_data = b'\x89PNG\r\n\x1a\n' + b'\x00' * 100
    file = FileStorage(stream=io.BytesIO(png_data), filename='test.png')
    path = FilesService.validate_and_save_file(file)
    assert path is not None
    FilesService.cleanup_file(path)

def test_pdf_allowed():
    pdf_data = b'%PDF-1.4' + b'\x00' * 100
    file = FileStorage(stream=io.BytesIO(pdf_data), filename='test.pdf')
    path = FilesService.validate_and_save_file(file)
    assert path is not None
    FilesService.cleanup_file(path)

def test_file_size_exceeded():
    large_data = b'%PDF-1.4' + b'\x00' * (26 * 1024 * 1024)
    file = FileStorage(stream=io.BytesIO(large_data), filename='large.pdf')
    with pytest.raises(FileValidationError, match="size exceeds"):
        FilesService.validate_and_save_file(file)
