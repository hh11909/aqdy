import os
import uuid
import tempfile
from werkzeug.datastructures import FileStorage

class FileValidationError(ValueError):
    pass

class FilesService:
    ALLOWED_MAGIC = {
        b'\xff\xd8\xff': 'image/jpeg',
        b'\x89PNG\r\n\x1a\n': 'image/png',
        b'%PDF': 'application/pdf',
        b'\x00\x00\x00 ftypheic': 'image/heic',
        b'\x00\x00\x00\x18ftypheic': 'image/heic',
        b'\x00\x00\x00\x1cftypheic': 'image/heic',
        b'\x00\x00\x00\x20ftypheic': 'image/heic',
    }

    MAX_FILE_SIZE = 25 * 1024 * 1024  # 25 MB limit
    MAX_FILES_COUNT = 10

    @classmethod
    def validate_and_save_file(cls, file: FileStorage) -> str:
        if not file or not file.filename:
            raise FileValidationError("Invalid file or filename")

        # Read first 32 bytes for magic number check
        header = file.stream.read(32)
        file.stream.seek(0)

        matched = False
        for magic, _ in cls.ALLOWED_MAGIC.items():
            if header.startswith(magic):
                matched = True
                break

        # Additional check for HEIC/HEIF variations
        if not matched and len(header) >= 12 and header[4:8] == b'ftyp':
            ftype = header[8:12]
            if ftype in (b'heic', b'heix', b'mif1', b'msf1'):
                matched = True

        if not matched:
            raise FileValidationError("Unsupported file type. Only JPG, PNG, HEIC, and PDF are allowed.")

        # Check size
        file.stream.seek(0, os.SEEK_END)
        size = file.stream.tell()
        file.stream.seek(0)

        if size > cls.MAX_FILE_SIZE:
            raise FileValidationError("File size exceeds the 25MB limit.")

        # Save to temp folder
        temp_dir = tempfile.gettempdir()
        filename = f"{uuid.uuid4()}_{file.filename}"
        file_path = os.path.join(temp_dir, filename)
        file.save(file_path)

        return file_path

    @staticmethod
    def cleanup_file(file_path: str):
        if file_path and os.path.exists(file_path):
            try:
                os.remove(file_path)
            except Exception:
                pass
