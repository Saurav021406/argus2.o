"""Regression tests for what the distributable ARGUS wheel contains."""

import importlib.util
import shutil
import subprocess
import sys
from pathlib import Path
from zipfile import ZipFile

import pytest


def test_wheel_contains_argus_subpackages_and_sql_server(tmp_path):
    # Build from an isolated source copy without fetching dependencies or
    # writing build artifacts into the developer's checkout.
    for dependency in ("setuptools", "wheel"):
        if importlib.util.find_spec(dependency) is None:
            pytest.skip(f"Packaging test requires {dependency}")

    root = Path(__file__).resolve().parents[1]
    source = tmp_path / "source"
    source.mkdir()
    shutil.copytree(
        root / "argus", source / "argus",
        ignore=shutil.ignore_patterns("__pycache__", "*.pyc"),
    )
    for name in (
        "pyproject.toml", "README.md", "argus_server.py",
        "argus_office.py", "argus_sqlserver.py",
    ):
        shutil.copy2(root / name, source / name)

    dist = tmp_path / "dist"
    dist.mkdir()
    result = subprocess.run(
        [
            sys.executable, "-c",
            "from setuptools.build_meta import build_wheel; "
            "import sys; build_wheel(sys.argv[1])", str(dist),
        ],
        cwd=source, capture_output=True, text=True, check=False,
    )
    assert result.returncode == 0, result.stdout + result.stderr

    wheels = list(dist.glob("*.whl"))
    assert len(wheels) == 1
    with ZipFile(wheels[0]) as wheel:
        names = set(wheel.namelist())

    # Missing subpackages were invisible when tests ran directly from source.
    expected = {
        "argus/__init__.py",
        "argus/local_cli.py",
        "argus/actions/action_space.py",
        "argus/core/planner.py",
        "argus/data/episode.py",
        "argus/language/instruction_encoder.py",
        "argus/perception/capture.py",
        "argus/policy/policy.py",
        "argus/safety/validator.py",
        "argus/training/dataset.py",
        "argus_server.py",
        "argus_office.py",
        "argus_sqlserver.py",
    }
    assert expected <= names, f"Missing wheel files: {sorted(expected - names)}"
    assert not any(name.startswith("tests/") for name in names)
