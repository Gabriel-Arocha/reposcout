"""One test for the single-python fixture CLI."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
from main import main


def test_main_returns_zero(capsys):
    rc = main()
    assert rc == 0
    captured = capsys.readouterr()
    assert "hello" in captured.out
