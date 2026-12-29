import pytest

from starry.db.session import Database


@pytest.mark.asyncio
async def test_startup_creates_missing_sqlite_directory(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    for _ in range(2):
        db = Database("sqlite+aiosqlite:///./data/starry.db")
        try:
            await db.initialize()
            assert (tmp_path / "data/starry.db").is_file()
        finally:
            await db.dispose()
